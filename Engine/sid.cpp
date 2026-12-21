#include "tempo.hpp"
#include "wave.hpp"
#include "sid_trace.hpp"
#ifdef RETRO_SID
#include <sidplayfp/sidplayfp.h>
#include <sidplayfp/SidTune.h>
#include <sidplayfp/SidDatabase.h>
#include "end.hpp"
#include <sidplayfp/SidTuneInfo.h>
#include <sidplayfp/SidConfig.h>
#include <sidplayfp/builders/sidlite.h>
#include <filesystem>
Song sid(const std::vector<uint8_t>& data,const Options& opt){
    fail(data.size()<118,"SID-Header unvollstaendig.");
    fail(data.size()>1024*1024,"SID-Datei zu gross.");
    SidTune tune(data.data(),static_cast<uint_least32_t>(data.size()));
    fail(!tune.getStatus(),std::string("SID-Datei: ")+tune.statusString());
    Song s;
    s.format=std::string(reinterpret_cast<const char*>(data.data()),4);
    s.name=std::string(reinterpret_cast<const char*>(data.data()+22),32);
    if(auto pos=s.name.find('\0');pos!=std::string::npos)s.name.resize(pos);
    s.subsongs=int(tune.getInfo()->songs());
    fail(opt.song>s.subsongs,"SID-Subsong existiert nicht.");
    s.selectedSong=int(tune.selectSong(unsigned(opt.song)));
    fail(s.selectedSong<1,"SID-Subsong konnte nicht gewaehlt werden.");
    s.model=opt.model?opt.model:(tune.getInfo()->sidModel(0)==SidTuneInfo::SIDMODEL_8580?8580:6581);
    if(opt.info)return s;
    double seconds=opt.seconds;
    if(seconds==0&&!opt.database.empty()){
        SidDatabase db;
        if(db.open(opt.database.c_str())){
            auto ms=db.lengthMs(tune);
            if(ms>0){seconds=std::min(ms/1000.,1800.);s.source=ms>1800000?"Limit":"Database";}
        }
        if(!seconds)s.warnings.push_back("Kein passender Eintrag in Songlengths.md5.");
    }
    bool estimate=seconds==0;
    if(estimate){seconds=600;s.source="Limit";}
    EndDetector detector;
    // Explicit clock selection; files with unknown/both clocks default to PAL.
    bool ntsc=tune.getInfo()->clockSpeed()==SidTuneInfo::CLOCK_NTSC;
    double clock=ntsc?1022727.0:985248.0;
    SIDLiteBuilder builder("SolarQuest");
    sidplayfp engine;
    std::vector<uint8_t> kernal,basic,chargen;
    if(!opt.romDir.empty()){
        auto dir=std::filesystem::path(opt.romDir);
        auto rom=[&](const char* name,size_t count){
            auto path=dir/name;
            if(!std::filesystem::exists(path))return std::vector<uint8_t>{};
            auto buf=readFile(path.string());fail(buf.size()!=count,std::string("Ungueltige ROM-Groesse: ")+name);return buf;
        };
        kernal=rom("kernal.rom",8192);basic=rom("basic.rom",8192);chargen=rom("chargen.rom",4096);
        if(!kernal.empty())engine.setKernal(kernal.data());
        if(!basic.empty())engine.setBasic(basic.data());
        if(!chargen.empty())engine.setChargen(chargen.data());
    }
    SidConfig config;
    config.sidEmulation=&builder;
    config.forceSidModel=opt.model!=0;
    config.defaultSidModel=opt.model==8580?SidConfig::MOS8580:SidConfig::MOS6581;
    config.frequency=44100;
    config.powerOnDelay=0x1000;
    config.defaultC64Model=ntsc?SidConfig::NTSC:SidConfig::PAL;
    config.forceC64Model=true;
    config.samplingMethod=SidConfig::INTERPOLATE;
    fail(!engine.config(config),std::string("SID-Konfiguration: ")+engine.error());
    fail(!engine.load(&tune),std::string("SID-Laden: ")+engine.error());
    int chips=int(engine.installedSIDs());
    fail(chips<1||chips>3,"Keine unterstuetzte SID-Chip-Konfiguration erkannt.");
    PulseAnalysis pulse;
    SidTrace trace(s,chips,clock,opt.noise);
    fail(opt.voice>=chips*3,"Stimme nicht vorhanden.");
    bool stereo=chips>1&&opt.voice<0;
    engine.initMixer(stereo);
    Wave wave(opt,stereo?2:1,chips*3,44100);
    if(opt.voice>=0){
        for(int i=0;i<chips*3;i++)if(i!=opt.voice)engine.mute(i/3,i%3,true);
    }
    for(int i:opt.muted)engine.mute(i/3,i%3,true);
    std::vector<short> pcm(8192);
    constexpr unsigned cycles=1000;
    int64_t total=0,limit=std::llround(clock*seconds);
    while(total<limit){
        unsigned step=unsigned(std::min<int64_t>(cycles,limit-total));
        int produced=engine.play(step);
        if(produced<0)throw std::runtime_error(std::string("SID-Emulation: ")+engine.error());
        fail(produced>int(pcm.size())/(stereo?2:1),"SID-Pufferlimit ueberschritten.");
        if(produced>0){
            unsigned samples=engine.mix(pcm.data(),unsigned(produced));
            if(opt.muted.size()==size_t(chips*3))std::fill_n(pcm.begin(),samples,0);
            wave.append(pcm.data(),samples);
        }
        double start=double(total)/clock;
        total+=step;
        if(opt.voice>=0)continue;
        bool sample=estimate && total*50>=int64_t(detector.frames.size()+1)*int64_t(clock);
        uint64_t signature=0;
        bool active=false;
        for(int c=0;c<chips;c++){
            uint8_t regs[32]={};
            fail(!engine.getSidStatus(unsigned(c),regs),"SID-Register konnten nicht gelesen werden.");
            pulse.read(c,regs,start);
            trace.frame(c,regs,start);
            if(sample)for(int v=0;v<21;v+=7){
                int f=regs[v]+256*regs[v+1];
                bool gate=(regs[24]&15)&&(regs[v+4]&1)&&(regs[v+4]&240)&&f;
                active|=gate;
                signature=signature*65537+(gate?f:0);
            }
        }
        if(sample){
            double end=detector.add(signature,active);
            if(end>0){
                Options fixed=opt;fixed.seconds=end;
                wave.discard(opt.wave);
                auto trimmed=sid(data,fixed);
                trimmed.source=active||detector.frames.size()-detector.lastActive<500?"Loop":"Silence";
                trimmed.warnings.push_back("Geschaetztes SID-Ende. Bei langen Pausen oder wiederholten Abschnitten bitte pruefen.");
                return trimmed;
            }
        }
    }
    wave.finish(s,double(total)/clock);
    s.duration=double(total)/clock; trace.finish(s.duration);
    if(opt.voice<0)pulse.finish(s);

    s.warnings.push_back(std::string("SID: ")+(ntsc?"NTSC":"PAL")+", "+std::to_string(chips)+" Chip(s), Register-Abtastung ca. 1 ms. SID-Dateien haben meist kein eindeutiges Ende.");
    s.warnings.push_back("Gate und Frequenz werden in Noten umgerechnet. Arpeggios erscheinen als schnelle Noten; Vibrato, Slide, Retrigger und Rauschen sind nur angenaehert. Filter, PWM, ADSR und Samples sind kein MIDI.");
    s.warnings.push_back("Tempoautomatik aus SID-Registerimpulsen. Halb- oder Doppeltempo moeglich. Ohne stabilen Puls dienen 125 BPM nur als Ersatz. Einige RSID-Titel benoetigen C64-ROMs oder spezielle Emulationsfunktionen und koennen scheitern.");
    if(!opt.noise)s.warnings.push_back("Reine Rausch-Stimmen ausgelassen; fuer Perkussion Option 'Rauschen einschliessen' aktivieren.");
    return s;
}
#else
Song sid(const std::vector<uint8_t>&,const Options&){
    throw std::runtime_error("SID-Engine fehlt. libsidplayfp >= 3.0 mit SIDLiteBuilder installieren und App erneut bauen.");
}
#endif
