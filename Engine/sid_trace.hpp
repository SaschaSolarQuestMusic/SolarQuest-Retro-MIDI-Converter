#pragma once
#include "retro.hpp"
// SID register snapshot -> separate monophonic note streams. Clock unit is Hz.
struct SidTrace {
    Song& song;
    double clock;
    bool noise;
    std::vector<int> active;
    size_t noteCount=0, events=0;
    std::array<double,9> lastPitch{};
    explicit SidTrace(Song& s,int chips,double hz,bool includeNoise):song(s),clock(hz),noise(includeNoise),active(chips*3,-1) {
        song.tracks.resize(chips*3);
        for(int i=0;i<chips*3;i++)song.tracks[i].name="SID "+std::to_string(i/3+1)+" Stimme "+std::to_string(i%3+1);
    }
    void frame(int chip,const uint8_t regs[32],double time) {
        for(int v=0;v<3;v++) {
            int i=chip*3+v, base=7*v;auto& t=song.tracks.at(i);
            unsigned freq=unsigned(regs[base])|(unsigned(regs[base+1])<<8);
            unsigned control=regs[base+4];
            bool audible=(control&1)&&!(control&8)&&(control&0xf0)&&freq>0&&(noise||(control&0x70));
            if(!audible){closeNote(t,active[i],time);continue;}
            double hz=freq*clock/16777216.0;
            double midi=69.0+12*std::log2(hz/440.0);
            int pitch=int(std::lround(midi));
            if(pitch<0||pitch>127){closeNote(t,active[i],time);continue;}
            // Keep gradual motion on one MIDI note. Large steps start a new note.
            int sustain=regs[base+6]>>4;
            int volume=regs[24]&15;
            int expression=std::lround(volume*127.0/15);
            double step=std::abs(midi-lastPitch[i]);
            lastPitch[i]=midi;
            if(active[i]>=0){
                auto& n=t.notes.back();
                double cents=(midi-n.pitch)*100;
                if((step<0.82||pitch==n.pitch) && std::abs(cents)<=2400){
                    double last=n.changes.empty()?n.cents:n.changes.back().cents;
                    int level=n.changes.empty()?n.expression:n.changes.back().expression;
                    if((std::abs(last-cents)>=1.0||expression!=level)&&
                       (n.changes.empty()||time-n.changes.back().time>=0.0039)){
                        fail(++events>1500000,"Zu viele Modulationen. Dauer reduzieren.");
                        n.changes.push_back({time,cents,expression});
                    }
                    continue;
                }
            }
            int velocity=std::clamp(72+3*sustain-(regs[base+5]>>4),1,127);
            fail(++noteCount>250000,"Notenlimit erreicht; bitte kuerzeren Ausschnitt waehlen.");
            startNote(t,active[i],time,pitch,velocity,100*(midi-pitch));
            t.notes.back().expression=expression;
            if(t.sounds.size()<128){
                std::string shape;
                if(control&16)shape+="TRI ";
                if(control&32)shape+="SAW ";
                if(control&64)shape+="PULSE ";
                if(control&128)shape+="NOISE ";
                int ad=regs[base+5],sr=regs[base+6];
                std::ostringstream key;
                key<<shape<<"ADSR "<<(ad>>4)<<"-"<<(ad&15)<<"-"<<(sr>>4)<<"-"<<(sr&15)
                   <<" CTRL "<<control<<" PW "<<((control&64)?regs[base+2]+256*(regs[base+3]&15):0);
                t.sounds.emplace(key.str(),time);
            }
        }
    }
    void finish(double time) {
        for(size_t i=0;i<active.size();i++){
            auto& t=song.tracks[i];
            closeNote(t,active[i],time);
            t.notes.erase(std::remove_if(t.notes.begin(),t.notes.end(),
                [](const Note& n){return n.end-n.start<0.0025;}),t.notes.end());
        }
    }
};
