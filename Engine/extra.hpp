#pragma once
#include "wave.hpp"
#include <cstring>
#ifdef RETRO_XMP
#include <xmp.h>
struct ExtraModule {
    xmp_context ctx=xmp_create_context();
    xmp_module_info info{};
    bool started=false;
    ExtraModule(const std::vector<uint8_t>& data){
        fail(!ctx,"libxmp fehlt.");
        if(xmp_load_module_from_memory(ctx,data.data(),long(data.size()))!=0){
            xmp_free_context(ctx);throw std::runtime_error("Trackerformat nicht erkannt.");
        }
        xmp_get_module_info(ctx,&info);
    }
    ~ExtraModule(){if(started)xmp_end_player(ctx);xmp_release_module(ctx);xmp_free_context(ctx);}
};
#endif
static Song extraTracker(const std::vector<uint8_t>& data,const Options& opt){
#ifdef RETRO_XMP
    ExtraModule x(data);auto& m=*x.info.mod;Song s;
    s.xmp=true;s.name=std::string(m.name,strnlen(m.name,sizeof m.name));
    s.format="libxmp / "+std::string(m.type,strnlen(m.type,sizeof m.type));
    s.subsongs=std::max(1,x.info.num_sequences);s.selectedSong=std::max(1,opt.song);
    fail(s.selectedSong>s.subsongs||m.chn<=0||m.chn>XMP_MAX_CHANNELS,"Sequenz oder Kanalzahl ungueltig.");
    fail(opt.instrument>=0,"Instrument-Solo nur mit libopenmpt.");
    if(opt.info)return s;
    fail(xmp_start_player(x.ctx,48000,0)!=0,"libxmp konnte nicht starten.");
    x.started=true;
    if(s.selectedSong>1)fail(xmp_set_position(x.ctx,x.info.seq_data[s.selectedSong-1].entry_point)<0,"Sequenz fehlt.");
    Wave wav(opt,2,m.chn);
    for(int i:opt.muted)fail(i<0||i>=m.chn||xmp_channel_mute(x.ctx,i,1)<0,"Kanal fehlt.");
    s.tracks.resize(m.chn);
    std::vector<int> active(m.chn,-1);
    for(int c=0;c<m.chn;c++)s.tracks[c].name="Tracker Kanal "+std::to_string(c+1);
    s.bpm=opt.bpm?opt.bpm:std::clamp(m.bpm,20,400);
    int64_t done=0,limit=std::llround(48000*(opt.seconds?opt.seconds:1800));
    int notes=0;
    while(done<limit){
        int rc=xmp_play_frame(x.ctx);
        if(rc==-XMP_END)break;
        fail(rc!=0,"libxmp Wiedergabefehler.");
        xmp_frame_info frame{};xmp_get_frame_info(x.ctx,&frame);
        if(frame.loop_count>0||frame.sequence!=s.selectedSong-1)break;
        fail(!frame.buffer||frame.buffer_size<4,"Leerer Tracker-Puffer.");
        double time=done/48000.;
        if(frame.speed>0)s.trackerTempo(time,frame.bpm*6.0/frame.speed,frame.bpm,frame.speed);
        if(!frame.frame)for(int c=0;c<m.chn;c++){
            auto e=frame.channel_info[c].event;auto& t=s.tracks[c];
            if(e.ins&&e.ins<=m.ins){
                auto& inst=m.xxi[e.ins-1];
                t.sounds.emplace(std::to_string(e.ins)+" "+std::string(inst.name,strnlen(inst.name,sizeof inst.name)),time);
            }
            if(e.note>=XMP_KEY_OFF)closeNote(t,active[c],time);
            else if(e.note){
                fail(++notes>250000,"Notenlimit erreicht.");
                startNote(t,active[c],time,e.note-1,std::clamp(int(frame.channel_info[c].volume)*2,1,127));
            }
        }
        int64_t count=std::min<int64_t>(limit-done,frame.buffer_size/4);
        wav.append(static_cast<int16_t*>(frame.buffer),count*2);
        done+=count;
    }
    fail(!done,"Leere Tracker-Sequenz.");
    s.duration=done/48000.;s.source=done<limit?"Tracker":opt.seconds?"Manual":"Limit";
    for(int c=0;c<m.chn;c++)closeNote(s.tracks[c],active[c],s.duration);
    wav.finish(s);
    s.warnings.push_back("libxmp: MIDI aus Pattern-Noten, Effekte und Ausklingzeiten nur im Audio.");
    return s;
#else
    throw std::runtime_error("Optionales libxmp installieren und neu bauen.");
#endif
}
static Song sampleBank(const std::vector<uint8_t>& data,const Options& opt){
    namespace fs=std::filesystem;
    fs::path dir(opt.samples);
    fail(!fs::is_directory(dir)||!fs::is_empty(dir),"Leeren Zielordner fuer Samples waehlen.");
    Song s;int written=0;
    std::ofstream list(dir/"Samples.txt");
    auto save=[&](int slot,const std::string& name,const uint8_t* src,size_t frames,int nch,bool wide,int rate,int begin,int end){
        if(!frames||!src)return;
        fail(frames>64000000,"Sample zu gross.");
        Options out;out.wave=(dir/("Sample-"+std::to_string(slot)+".wav")).string();
        Wave w(out,nch,1,rate);
        std::vector<int16_t> pcm(4096);
        for(size_t offset=0;offset<frames*nch;offset+=pcm.size()){
            size_t n=std::min(pcm.size(),frames*nch-offset);
            if(wide)std::memcpy(pcm.data(),src+2*offset,n*2);
            else for(size_t i=0;i<n;i++)pcm[i]=int16_t(int8_t(src[offset+i])*256);
            w.append(pcm.data(),n);
        }
        Song dummy;w.finish(dummy);written++;
        list<<slot<<" | "<<safeText(name)<<" | "<<frames<<" frames | "<<rate<<" Hz | loop "<<begin<<".."<<end<<"\n";
    };
    std::string magic=data.size()>=1084?std::string((const char*)data.data()+1080,4):"";
    if(magic=="M.K."||magic=="M!K!"||magic=="4CHN"||magic=="FLT4"){
        fail(!data[950]||data[950]>128,"MOD-Reihenfolge ungueltig.");
        size_t pos=1084+1024*(1+*std::max_element(data.begin()+952,data.begin()+952+data[950]));
        for(int i=0;i<31;i++){
            auto h=data.data()+20+30*i;
            auto words=[&](int j){return (256*h[j]+h[j+1])*2;};
            int n=words(22),loop=words(26),len=words(28);
            fail(pos+n>data.size(),"MOD-Sampledaten unvollstaendig.");
            int tune=h[24]&15;if(tune>=8)tune-=16;
            save(i+1,std::string((const char*)h,strnlen((const char*)h,22)),data.data()+pos,n,1,false,
                 std::lround(8287.14*std::exp2(tune/96.)),len>2?loop:0,len>2?loop+len:0);
            pos+=n;
        }
    }else{
#ifdef RETRO_XMP
        ExtraModule x(data);auto& m=*x.info.mod;
        for(int i=0;i<m.smp;i++){
            auto& a=m.xxs[i];
            if(a.len<=0||(a.flg&XMP_SAMPLE_SYNTH))continue;
            int channels=1;
#ifdef XMP_SAMPLE_STEREO
            if(a.flg&XMP_SAMPLE_STEREO)channels=2;
#endif
            save(i+1,std::string(a.name,strnlen(a.name,sizeof a.name)),a.data,a.len,channels,a.flg&XMP_SAMPLE_16BIT,8363,
                 a.flg&XMP_SAMPLE_LOOP?a.lps:0,a.flg&XMP_SAMPLE_LOOP?a.lpe:0);
        }
#else
        throw std::runtime_error("Samplebank bei diesem Format nur mit libxmp. Alternativ Instrument-WAV verwenden.");
#endif
    }
    list.close();fail(!list||!written,"Keine exportierbaren PCM-Samples oder Schreibfehler.");
    return s;
}
static void formats(Song& s){
    auto list=openmpt_get_supported_extensions();
    if(list){
        s.warnings.emplace_back(std::string("libopenmpt: ")+list);
        openmpt_free_string(list);
    }
#ifdef RETRO_XMP
    std::string names="libxmp (Zusatzplayer): ";
    for(auto p=xmp_get_format_list();p&&*p;++p){names+=*p;names+=" | ";}
    s.warnings.push_back(names);
#else
    s.warnings.emplace_back("libxmp ist optional. Fuer weitere Formate installieren und Projekt neu bauen.");
#endif
}
