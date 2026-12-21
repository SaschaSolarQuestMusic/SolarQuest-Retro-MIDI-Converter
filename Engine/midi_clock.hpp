#pragma once
#include "retro.hpp"
#include <iterator>
// MIDI and the display share the same quantized tempo events. Each segment
// starts on a whole tick. Keep the actual elapsed time at that tick.
struct MidiClock {
    static constexpr int division=960;
    struct Part { uint32_t tick, us; double start; };
    std::vector<Part> parts;
    bool fallback=false;
    static uint32_t micros(double bpm){
        return uint32_t(std::clamp(std::llround(60000000./bpm),1LL,16777215LL));
    }
    static double rounded(double bpm){return std::round(bpm*100)/100;}
    static bool usable(const Tempo& t) {
        return t.quality>=2 && std::isfinite(t.bpm) && t.bpm>=20 && t.bpm<=400;
    }
    explicit MidiClock(const Song& song,double overrideBpm=0){
        if(overrideBpm>0){
            parts.push_back({0,micros(overrideBpm),0});return;
        }
        auto first=std::find_if(song.tempos.begin(),song.tempos.end(),usable);
        if(first==song.tempos.end()){
            fallback=true;
            parts.push_back({0,micros(125),0});return;
        }
        double current=rounded(first->bpm);
        parts.push_back({0,micros(current),0});
        for(auto it=first+1;it!=song.tempos.end();++it){
            if(!usable(*it))continue;
            double candidate=rounded(it->bpm);
            if(it->quality==2){
                if(std::abs(candidate-current)<0.10-1e-8)continue;
                // Suppress an isolated jump between two similar SID windows.
                auto next=it+1;
                if(next!=song.tempos.end()&&usable(*next)&&
                   std::abs(next->bpm-current)<0.10)continue;
            }
            auto us=micros(candidate);
            if(us==parts.back().us)continue;
            const auto prior=parts.back();
            uint32_t tick=toTicks(it->start);
            double time=prior.start+(double(tick)-prior.tick)*prior.us/(division*1e6);
            if(tick==prior.tick)parts.pop_back();
            parts.push_back({tick,us,time});
            current=candidate;
        }
    }
    uint32_t toTicks(double time)const{
        auto it=std::upper_bound(parts.begin(),parts.end(),time,
            [](double t,const Part& p){return t<p.start;});
        const auto& p=it==parts.begin()?parts.front():*std::prev(it);
        return uint32_t(std::max(0LL,std::llround(p.tick+(time-p.start)*division*1e6/p.us)));
    }
    double initial()const{return rounded(60000000./parts.front().us);}
};
