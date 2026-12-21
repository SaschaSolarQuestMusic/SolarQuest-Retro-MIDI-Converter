#include "wave.hpp"
#include <libopenmpt/libopenmpt_ext.h>
#include "extra.hpp"
#include <memory>
#include <cctype>
static void silent(const char*,void*){}
static std::string owned(const char* x){ if(!x)return {}; std::string r(x);openmpt_free_string(x);return r; }
static Song loadTracker(const std::vector<uint8_t>& data,const Options& opt){
    if(!opt.samples.empty())return sampleBank(data,opt);
    if(opt.useXmp)return extraTracker(data,opt);
    int err=0;const char* msg=nullptr;
    auto* ext=openmpt_module_ext_create_from_memory(data.data(),data.size(),silent,nullptr,nullptr,nullptr,&err,&msg,nullptr);
    auto error=owned(msg);
#ifdef RETRO_XMP
    if(!ext)return extraTracker(data,opt);
#endif
    fail(!ext,"Tracker-Datei nicht erkannt: "+error);
    std::unique_ptr<openmpt_module_ext,decltype(&openmpt_module_ext_destroy)> m(ext,openmpt_module_ext_destroy);
    auto* raw=openmpt_module_ext_get_module(ext);
    Song s;
    s.name=owned(openmpt_module_get_metadata(raw,"title"));
    s.format=owned(openmpt_module_get_metadata(raw,"type_long"));
    s.subsongs=std::max(1,int(openmpt_module_get_num_subsongs(raw)));
    s.selectedSong=opt.song>0?opt.song:1;
    fail(s.selectedSong>s.subsongs,"Subsong existiert nicht.");
    fail(!openmpt_module_select_subsong(raw,s.selectedSong-1),"Subsong konnte nicht gewaehlt werden.");
    if(opt.info)return s;
    openmpt_module_set_repeat_count(raw,0);
    int channels=openmpt_module_get_num_channels(raw);
    fail(channels<1||channels>256,"Kanalzahl nicht unterstuetzt.");
    Wave wave(opt,2,channels);
    bool instruments=openmpt_module_get_num_instruments(raw)>0;
    int slots=instruments?openmpt_module_get_num_instruments(raw):openmpt_module_get_num_samples(raw);
    fail(opt.instrument>=slots&&opt.instrument>=0,"Instrument existiert nicht.");
    if(!opt.muted.empty()||opt.instrument>=0){
        openmpt_module_ext_interface_interactive api{};
        fail(!openmpt_module_ext_get_interface(ext,"interactive",&api,sizeof api),"Tracker-Mixer fehlt.");
        if(opt.instrument>=0)for(int j=0;j<slots;j++)if(j!=opt.instrument)
            fail(!api.set_instrument_mute_status(ext,j,1),"Instrument kann nicht isoliert werden.");
        for(int i:opt.muted)fail(!api.set_channel_mute_status(ext,i,1),"Kanal kann nicht stummgeschaltet werden.");
    }
    s.tracks.resize(channels);
    for(int c=0;c<channels;c++)s.tracks[c].name="Tracker Kanal "+std::to_string(c+1);
    std::vector<int> active(channels,-1);
    std::vector<int> velocity(channels,96);
    struct FX { int vib=0,trem=0,porta=0,up=0,down=0,volSlide=0; double phase=0,amp=0,base=0,target=0; int level=127; };
    std::vector<FX> effects(channels);
    auto format=owned(openmpt_module_get_metadata(raw,"type"));
    bool classic=format=="mod"||format=="xm";
    size_t events=0;
    constexpr int sampleRate=48000, chunk=48; // 1 ms row sampling
    int16_t pcm[2*chunk]; int oldOrder=-1, oldPattern=-1, oldRow=-1;
    int64_t elapsed=0, maxSamples=int64_t((opt.seconds>0?opt.seconds:1800)*sampleRate);
    const double declaredDuration=openmpt_module_get_duration_seconds(raw);
    if(std::isfinite(declaredDuration)&&declaredDuration>0)maxSamples=std::min(maxSamples,int64_t(std::llround(declaredDuration*sampleRate)));
    bool gotTempo=false;
    size_t noteCount=0;
    while(elapsed<maxSamples){
        size_t count=openmpt_module_read_interleaved_stereo(raw,sampleRate,std::min<int64_t>(chunk,maxSamples-elapsed),pcm);
        if(!count)break;
        wave.append(pcm,2*count);
        double at=double(elapsed)/sampleRate;
        elapsed+=count;
        if(!gotTempo){
            double bpm=openmpt_module_get_current_estimated_bpm(raw);
            s.bpm=std::isfinite(bpm)&&bpm>=20&&bpm<=400?bpm:125;
            gotTempo=true;
        }
        double tick=2.5/std::max(1.0,openmpt_module_get_current_tempo2(raw));
        int speed=std::clamp(int(openmpt_module_get_current_speed(raw)),1,255);
        double rawTempo=openmpt_module_get_current_tempo2(raw);
        double musical=openmpt_module_get_current_estimated_bpm(raw);
        if(format=="mod"&&rawTempo>0)musical=rawTempo*6.0/speed;
        s.trackerTempo(at,musical,rawTempo,speed);
        int order=openmpt_module_get_current_order(raw),pattern=openmpt_module_get_current_pattern(raw),row=openmpt_module_get_current_row(raw);
        if(pattern<0||row<0||(order==oldOrder&&pattern==oldPattern&&row==oldRow))continue;
        oldOrder=order;oldPattern=pattern;oldRow=row;
        for(int c=0;c<channels;c++){
            auto val=[&](int n){return int(openmpt_module_get_pattern_row_channel_command(raw,pattern,row,c,n));};
            int slot=val(1);
            if(slot>0&&slot<=slots){
                auto name=owned(instruments?openmpt_module_get_instrument_name(raw,slot-1):openmpt_module_get_sample_name(raw,slot-1));
                s.tracks[c].sounds.emplace(std::to_string(slot)+" "+name,at);
            }
            int note=val(0), param=val(5), hi=param>>4, lo=param&15;
            auto cmd=[&](int col){return owned(openmpt_module_format_pattern_row_channel_command(raw,pattern,row,c,col));};
            auto vol=cmd(2),fx=cmd(3);
            int level=(vol=="v"||vol=="V")?val(4):-1;
            if(classic&&fx=="C")level=param;
            if(level>=0)velocity[c]=std::clamp(int(std::round(level*127.0/64)),1,127);
            auto& f=effects[c];auto& t=s.tracks[c];
            bool slide=classic&&(fx=="3"||fx=="5")&&active[c]>=0;
            bool delay=classic&&fx=="E"&&hi==13;
            if(delay&&lo>=speed)continue;
            double onset=at+(delay?lo*tick:0);
            if(note>=1&&note<=120&&!slide&&onset<double(maxSamples)/sampleRate){
                fail(++noteCount>250000,"Notenlimit erreicht; bitte kuerzeren Ausschnitt waehlen.");
                startNote(t,active[c],onset,note-1,velocity[c]);
                f.base=f.target=f.phase=f.amp=0; f.level=127;
            }else if(note>=250){closeNote(t,active[c],at);continue;}
            if(active[c]<0)continue;
            auto& n=t.notes.back();
            if(level==0){closeNote(t,active[c],onset);continue;}
            if(level>0&&!note)f.level=velocity[c];
            if(classic&&fx=="E"&&hi==12&&lo<speed){
                closeNote(t,active[c],std::min(double(maxSamples)/sampleRate,at+lo*tick));continue;
            }
            if(!classic)continue;
            if(slide&&note)f.target=(note-1-n.pitch)*100;
            if(fx=="3"&&param)f.porta=param;
            if(fx=="1"&&param)f.up=param;
            if(fx=="2"&&param)f.down=param;
            bool volumeSlide=fx=="A"||fx=="5"||fx=="6";
            if(volumeSlide&&param)f.volSlide=param;
            bool arp=fx=="0"&&param;
            bool vib=fx=="4"||fx=="6";
            auto memory=[&](int& v){v=(hi?param&240:v&240)|(lo?lo:v&15);};
            if(fx=="4")memory(f.vib);
            if(fx=="7")memory(f.trem);
            // Classic effects use tracker ticks. Convert period offsets to cents.
            for(int k=0;k<speed;k++){
                double when=at+k*tick;
                if(when<n.start||when>=double(maxSamples)/sampleRate)continue;
                double period=428*std::exp2((60-n.pitch-f.base/100)/12.0);
                if(k&&slide){
                    double delta=1200*std::log2(period/std::max(1.0,period+(f.target>f.base?-1:1)*f.porta));
                    f.base=std::clamp(f.base+std::clamp(delta,std::min(0.,f.target-f.base),std::max(0.,f.target-f.base)),-2400.,2400.);
                }
                if(k&&(fx=="1"||fx=="2")){
                    double next=std::max(1.,period+(fx=="1"?-f.up:f.down));
                    f.base=std::clamp(f.base+1200*std::log2(period/next),-2400.,2400.);
                }
                if(k&&volumeSlide)f.level=std::clamp(f.level+2*((f.volSlide>>4)-(f.volSlide&15)),0,127);
                double bend=f.base;
                if(arp)bend+=100*(k%3==1?hi:k%3==2?lo:0);
                int expression=f.level;
                if(k&&vib){
                    f.phase+=6.283185307*(f.vib>>4)/64;
                    bend+=1200*std::log2(period/std::max(1.,period-2*(f.vib&15)*std::sin(f.phase)));
                }
                if(k&&fx=="7"){
                    f.amp+=6.283185307*(f.trem>>4)/64;
                    expression=std::clamp(int(f.level-4*(f.trem&15)*std::sin(f.amp)),0,127);
                }
                auto last=n.changes.empty()?Change{n.start,0,127}:n.changes.back();
                if(std::abs(last.cents-bend)>=0.5||last.expression!=expression){
                    fail(++events>1500000,"Zu viele Modulationen. Dauer reduzieren.");
                    n.changes.push_back({when,bend,expression});
                }
                if(!slide&&!vib&&!arp&&!volumeSlide&&fx!="1"&&fx!="2"&&fx!="7")break;
            }
        }
    }
    wave.finish(s);
    s.duration=double(elapsed)/sampleRate;
    for(int c=0;c<channels;c++)closeNote(s.tracks[c],active[c],s.duration);
    if(opt.bpm>0)s.bpm=opt.bpm;
    s.warnings.push_back("Tracker: Noten und Reihenfolge aus dem Pattern; Timing ca. 1 ms. Notenlaengen bis zur naechsten Note bzw. Note-off geschaetzt.");
    s.warnings.push_back("Sample-Stimmung, Instrument-Mapping, Retrigger, Slides, Arpeggios, Note-Delay, Lautstaerke-Huellkurven und Effekte nicht vollstaendig nachgebildet. MIDI enthaelt keine Samples.");
    s.warnings.push_back("Automatik exportiert Tempowechsel. Eine manuelle BPM-Vorgabe verwendet ein festes Tempo.");
    bool capped=elapsed>=int64_t((opt.seconds>0?opt.seconds:1800)*sampleRate);
    s.source=capped?(opt.seconds>0?"Manual":"Limit"):"Tracker";
    if(capped)s.warnings.push_back("Analyse am gewaehlten Zeitlimit beendet.");
    return s;
}
Song tracker(const std::vector<uint8_t>& data,const Options& opt){
    auto s=loadTracker(data,opt);
    if(!opt.info&&opt.samples.empty())formats(s);
    return s;
}
