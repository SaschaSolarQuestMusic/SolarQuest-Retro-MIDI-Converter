#include "../Engine/end.hpp"
#include "../Engine/sid_trace.hpp"
#include <cassert>
int main() {
    EndDetector loop, held;
    for(int i=0;i<4500;i++){
        assert(held.add(42,true)==0);
        assert(loop.add(i%3000,true)==(i==4499?60:0));
    }
    EndDetector jitter,unique;
    double end=0;
    for(int i=0;i<5500;i++){
        assert(unique.add(i+1,true)==0);
        int j=i%3000;
        if(i>=3000&&j%10==0)j++;
        if(!end)end=jitter.add(1+j,true);
    }
    assert(end>=60&&end<=61);
    Song s; SidTrace trace(s,1,985248.0,false);
    uint8_t r[32]={};int frequency=int(std::lround(440*16777216.0/985248.0));
    r[0]=frequency&255;r[1]=frequency>>8;r[4]=0x21;r[6]=0xf0;
    trace.frame(0,r,0);trace.frame(0,r,0.10);
    assert(s.tracks[0].notes.size()==1&&s.tracks[0].notes[0].pitch==69);
    frequency=int(std::lround(523.251*16777216.0/985248.0));
    r[0]=frequency&255;r[1]=frequency>>8;trace.frame(0,r,0.25);
    assert(s.tracks[0].notes.size()==2&&s.tracks[0].notes[1].pitch==72);
    assert(std::abs(s.tracks[0].notes[0].end-0.25)<1e-8);
    r[4]=0x20;trace.frame(0,r,0.5);assert(std::abs(s.tracks[0].notes[1].end-0.5)<1e-8);
    r[4]=0x81;trace.frame(0,r,0.75);assert(s.tracks[0].notes.size()==2);
    trace.finish(1);assert(s.tracks[1].notes.empty());
    Song noise;SidTrace trace2(noise,1,985248.0,true);trace2.frame(0,r,0);trace2.finish(0.1);
    assert(noise.tracks[0].notes.size()==1);
    Song motion;SidTrace curve(motion,1,985248.0,false);
    r[4]=0x21;r[24]=15;
    curve.frame(0,r,0);
    r[24]=10;r[0]+=20;
    curve.frame(0,r,.01);
    r[4]=0;curve.frame(0,r,.1);
    r[4]=0x21;curve.frame(0,r,.12);curve.finish(.121);
    const auto& notes=motion.tracks[0].notes;
    assert(notes.size()==1 && notes[0].changes.size()==1);
    assert(notes[0].changes[0].expression==85);
    assert(std::abs(notes[0].changes[0].cents-notes[0].cents)>1);
    std::cout<<"SID Register -> Note/Gate/Pitch/Rauschen: PASS\n";
}
