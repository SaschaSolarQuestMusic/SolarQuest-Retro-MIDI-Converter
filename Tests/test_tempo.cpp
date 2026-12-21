#include "../Engine/midi_clock.hpp"
#include "../Engine/tempo.hpp"
#include <cassert>
#include <random>
int main(){
    for(double rate:{90.,114.98,120.,125.,127.35,150.,175.}){
        std::vector<double> events;
        for(int i=0;i*60/rate<16;i++)
            events.push_back(std::round(i*60000/rate)/1000.);
        auto res=PulseAnalysis::fit(events,0);
        std::cout<<rate<<" -> "<<res.bpm<<" quality="<<res.quality<<std::endl;
        assert(std::abs(res.bpm-rate)<0.02&&res.quality>0);
    }
    Song test;
    test.tempos={{0,0,0,0,0},{16,114.98,0,0,2},{32,114.99,0,0,2},
                 {48,163,0,0,1},{64,114.98,0,0,2},{80,140,0,0,2},
                 {96,114.98,0,0,2},{112,121,0,0,2},{128,121,0,0,2}};
    MidiClock map(test);
    assert(!map.fallback && map.initial()==114.98 && map.parts.size()==2);
    assert(std::abs(map.parts[1].start-112)<0.001);
    assert(map.parts[1].us==MidiClock::micros(121));
    MidiClock manual(test,127.35);
    assert(manual.initial()==127.35&&manual.parts.size()==1);
    test.tempos={{0,114.98,0,0,1}};
    assert(MidiClock(test).fallback);
    assert(PulseAnalysis::fit({},0).quality==0);
    std::mt19937 rand(9);
    std::vector<double> events;
    for(double t=0;t<16;t+=.05+(rand()%550)*.001)events.push_back(t);
    assert(PulseAnalysis::fit(events,0).quality==0);
    PulseAnalysis trace;Song s;
    uint8_t regs[32]={};regs[1]=30;regs[24]=15;
    for(int i=0;i<32000;i++){
        regs[4]=(i%(i<16000?500:400)<45)?0x81:0x80;
        trace.read(0,regs,i/1000.);
    }
    s.duration=32;trace.finish(s);
    assert(s.tempos.size()==2&&std::abs(s.tempos[0].bpm-120)<.01&&std::abs(s.tempos[1].bpm-150)<.01);
}
