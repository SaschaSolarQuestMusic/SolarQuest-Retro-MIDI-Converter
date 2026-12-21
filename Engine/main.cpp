#include "midi_clock.hpp"
#include <map>
#include "retro.hpp"
#include <filesystem>
#include <set>
#include <cstring>
using Bytes=std::vector<uint8_t>;
static void be(Bytes& b,uint32_t n,int size){ for(int i=size-1;i>=0;i--)b.push_back(uint8_t(n>>(8*i))); }
static void vlq(Bytes& b,uint32_t n){
    uint8_t a[4];int i=0;a[i++]=n&127;
    while((n>>=7))a[i++]=uint8_t((n&127)|128);
    while(i)b.push_back(a[--i]);
}
static void textMeta(Bytes& b,int type,const std::string& str){
    auto s=safeText(str);b.push_back(0);b.push_back(255);b.push_back(uint8_t(type));vlq(b,uint32_t(s.size()));b.insert(b.end(),s.begin(),s.end());
}
static void chunk(Bytes& file,const char* tag,const Bytes& body){
    file.insert(file.end(),tag,tag+4);be(file,uint32_t(body.size()),4);file.insert(file.end(),body.begin(),body.end());
}
struct Event { uint32_t tick; int priority; Bytes message; };
static Bytes midi(const MidiClock& clock,const Song& s,const std::vector<int>& tracks,int transpose,const std::map<int,int>& shifts){
    fail(tracks.empty(),"Keine Spuren gewaehlt.");
    constexpr int division=MidiClock::division;
    auto ticks=[&](double when){return clock.toTicks(when);};
    Bytes file,header;be(header,1,2);be(header,uint32_t(tracks.size()+1),2);be(header,division,2);chunk(file,"MThd",header);
    Bytes tempo; textMeta(tempo,3,s.name.empty()?"SolarQuest Retro MIDI":s.name);
    uint32_t previousTempoTick=0;
    for(const auto& part:clock.parts){
        vlq(tempo,part.tick-previousTempoTick);
        tempo.insert(tempo.end(),{255,81,3});be(tempo,part.us,3);
        previousTempoTick=part.tick;
    }
    tempo.insert(tempo.end(),{0,255,47,0});chunk(file,"MTrk",tempo);
    int ordinal=0;
    for(int idx:tracks){
        const auto& t=s.tracks.at(size_t(idx)); Bytes b;textMeta(b,3,t.name);
        int ch=ordinal++%16;
        int range=2;
        for(const auto& n:t.notes)for(auto point:n.changes)
            range=std::max(range,int(std::ceil(std::abs(point.cents)/100)));
        range=std::min(range,24);
        for(auto pair:std::array<std::pair<int,int>,6>{{{101,0},{100,0},{6,range},{38,0},{101,127},{100,127}}})
            b.insert(b.end(),{0,uint8_t(0xb0|ch),uint8_t(pair.first),uint8_t(pair.second)});
        std::vector<Event> ev;
        for(const auto& n:t.notes){
            int pitch=n.pitch+transpose+(shifts.count(idx)?shifts.at(idx):0);if(pitch<0||pitch>127)continue;
            uint32_t a=ticks(n.start),z=std::max(a+1,ticks(n.end));
            int bend=std::clamp(int(std::lround(8192+n.cents*8192/(100.0*range))),0,16383);
            ev.push_back({a,1,{uint8_t(0xe0|ch),uint8_t(bend&127),uint8_t(bend>>7)}});
            ev.push_back({a,1,{uint8_t(0xb0|ch),11,uint8_t(n.expression)}});
            int previous=n.expression;
            for(auto point:n.changes){
                auto tick=std::max(a,ticks(point.time));
                if(tick>=z)continue;
                int value=std::clamp(int(std::lround(8192+point.cents*8192/(100.0*range))),0,16383);
                if(value!=bend)ev.push_back({tick,1,{uint8_t(0xe0|ch),uint8_t(value&127),uint8_t(value>>7)}});
                if(point.expression!=previous)ev.push_back({tick,1,{uint8_t(0xb0|ch),11,uint8_t(point.expression)}});
                bend=value;previous=point.expression;
            }
            ev.push_back({a,2,{uint8_t(0x90|ch),uint8_t(pitch),uint8_t(n.velocity)}});
            ev.push_back({z,0,{uint8_t(0x80|ch),uint8_t(pitch),0}});
        }
        std::stable_sort(ev.begin(),ev.end(),[](auto& a,auto& b){return a.tick!=b.tick?a.tick<b.tick:a.priority<b.priority;});
        uint32_t last=0;
        for(auto& e:ev){vlq(b,e.tick-last);b.insert(b.end(),e.message.begin(),e.message.end());last=e.tick;}
        b.insert(b.end(),{0,uint8_t(0xe0|ch),0,64,0,uint8_t(0xb0|ch),11,127,0,255,47,0});
        chunk(file,"MTrk",b);
    }return file;
}
static void writeMidi(const MidiClock& clock,const Song& song,const std::vector<int>& tracks,int transpose,const std::map<int,int>& shifts,const std::string& path){
    auto data=midi(clock,song,tracks,transpose,shifts);
    std::ofstream f(path,std::ios::binary|std::ios::trunc);
    fail(!f,"MIDI-Ausgabedatei kann nicht geschrieben werden.");
    f.write(reinterpret_cast<const char*>(data.data()),std::streamsize(data.size()));
    f.close();fail(!f,"MIDI konnte nicht vollstaendig geschrieben werden.");
}
int main(int argc,char** argv){
    try{
        fail(argc<2,"Aufruf: retro-engine Datei [--seconds 120] [--bpm 0] [--song 1] [--noise] [--midi Datei.mid] [--tracks 0,1] [--transpose 0]");
        std::string input=argv[1];Options options;std::map<int,int> shifts;
        for(int i=2;i<argc;i++){
            std::string a=argv[i];
            auto next=[&](){fail(i+1>=argc,"Argument fehlt: "+a);return std::string(argv[++i]);};
            if(a=="--info")options.info=true;
            else if(a=="--database")options.database=next();
            else if(a=="--seconds")options.seconds=std::stod(next());
            else if(a=="--bpm")options.bpm=std::stod(next());
            else if(a=="--song")options.song=std::stoi(next());
            else if(a=="--noise")options.noise=true;
            else if(a=="--rom-dir")options.romDir=next();
            else if(a=="--model"){
                auto v=next();fail(v!="0"&&v!="6581"&&v!="8580","SID-Modell ungueltig.");
                options.model=std::stoi(v);
            }
            else if(a=="--meter"){
                options.voice=std::stoi(next());
                fail(options.voice<0||options.voice>=9,"SID-Stimme ungueltig.");
            }
            else if(a=="--xmp")options.useXmp=true;
            else if(a=="--samples")options.samples=next();
            else if(a=="--instrument"){
                options.instrument=std::stoi(next())-1;
                fail(options.instrument<0,"Instrumentnummer beginnt bei 1.");
            }
            else if(a=="--wave")options.wave=next();
            else if(a=="--mute")options.muted.insert(std::stoi(next()));
            else if(a=="--midi")options.output=next();
            else if(a=="--tracks")options.trackList=next();
            else if(a=="--shift"){
                int index=std::stoi(next());
                int value=std::stoi(next());
                fail(index<0||index>=256||value<-48||value>48,"Ungueltige Spurtransposition.");
                shifts[index]=value;
            }
            else if(a=="--transpose")options.transpose=std::stoi(next());
            else throw std::runtime_error("Unbekanntes Argument: "+a);
        }
        fail(!std::isfinite(options.seconds)||options.seconds<0||options.seconds>1800,"Dauer muss 0 bis 1800 Sekunden sein.");
        fail(!std::isfinite(options.bpm)||(options.bpm!=0&&(options.bpm<20||options.bpm>400)),"BPM muss 0 (auto) oder 20 bis 400 sein.");
        fail(options.song<0||options.song>65535||options.transpose<-48||options.transpose>48,"Ungueltige Subsong-/Transpositionswerte.");
        fail(!options.wave.empty()&&!options.output.empty(),"Audio und MIDI separat anfordern.");
        auto data=readFile(input);
        bool isSid=data.size()>=4&&(!std::memcmp(data.data(),"PSID",4)||!std::memcmp(data.data(),"RSID",4));
        fail(options.voice>=0&&(!isSid||!options.output.empty()||!options.wave.empty()||options.seconds<=0),"Pegel erfordern SID und feste Dauer.");
        fail(isSid&&(options.instrument>=0||!options.samples.empty()),"SID hat keine Tracker-Samplebank.");
        fail(!options.samples.empty()&&(!options.wave.empty()||!options.output.empty()),"Samplebank separat exportieren.");
        auto song=isSid?sid(data,options):tracker(data,options);
        const MidiClock automatic(song);
        const MidiClock& clock=options.bpm>0?MidiClock(song,options.bpm):automatic;
        song.bpm=options.bpm>0?options.bpm:clock.initial();
        song.fallback=automatic.fallback;
        for(auto& p:automatic.parts)song.autoMap.push_back({p.start,p.us});
        if(!options.output.empty()){
            std::vector<int> tracks;
            if(options.trackList.empty()){
                for(size_t i=0;i<song.tracks.size();i++)if(!song.tracks[i].notes.empty())tracks.push_back(int(i));
            }else{
                std::stringstream ss(options.trackList);std::string token;std::set<int> seen;
                while(std::getline(ss,token,',')){
                    int n=std::stoi(token);fail(n<0||size_t(n)>=song.tracks.size(),"Spurindex ungueltig.");
                    if(seen.insert(n).second)tracks.push_back(n);
                }
            }
            // Never overwrite the original input, including a symlink/hardlink.
            std::error_code ec;
            bool same=std::filesystem::equivalent(input,options.output,ec);
            fail(same,"Ausgabe darf nicht die Eingabedatei sein.");
            writeMidi(clock,song,tracks,options.transpose,shifts,options.output);
        }
        if(song.tracks.size()>16)song.warnings.push_back("Mehr als 16 Spuren: MIDI-Filter nach Bedarf einzeln exportieren; MIDI-Kanaele werden nach 16 wiederverwendet.");
        json(song,std::cout);
        return 0;
    }catch(const std::exception& e){std::cerr<<e.what()<<"\n";return 1;}
}
