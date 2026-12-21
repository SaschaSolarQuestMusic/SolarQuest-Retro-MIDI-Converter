#pragma once
#include "retro.hpp"

// The replay clock is not the musical pulse. Collect attacks including noise
// even when percussion is filtered out of the MIDI export.
struct PulseAnalysis {
    std::array<int,9> last{};
    std::vector<double> hits;
    void read(int chip,const uint8_t* r,double at){
        bool attack=false;
        for(int v=0;v<3;v++){
            auto p=r+v*7;
            int& old=last[3*chip+v];
            int now=((p[4]&1)&&(p[4]&240)&&!(p[4]&8)&&(r[24]&15))?p[0]+256*p[1]:0;
            if(now&&(!old||now>1.08*old||old>1.08*now))attack=true;
            old=now;
        }
        if(attack&&(hits.empty()||at-hits.back()>=0.045))hits.push_back(at);
    }
    // Fit a repeating pulse to onset intervals in each time window.
    static Tempo fit(const std::vector<double>& h,double start){
        Tempo result{start,0,0,0,0};
        if(h.size()<9||h.back()-h.front()<4)return result;
        std::vector<double> hist(3400);
        for(size_t i=0;i<h.size();i++)for(size_t j=i+1;j<h.size();j++){
            int d=int(std::lround(1000*(h[j]-h[i])));
            if(d>=3360)break;
            for(int k=-18;k<=18;k++)if(d+k>=0)hist[d+k]+=1.-std::abs(k)/19.;
        }
        double best=0,period=0;
        for(int ms=300;ms<=833;ms++){
            double score=(hist[ms]+0.55*hist[2*ms]+0.32*hist[3*ms]+0.23*hist[4*ms])/h.size();
            score*=1.-0.16*std::abs(std::log2(ms/480.));
            if(score>best){best=score;period=ms/1000.;}
        }
        if(best<0.49)return result;
        // Regress longer integer multiples to reduce the effect of 1 ms binning.
        for(int pass=0;pass<2;pass++){
            double xy=0,xx=0;
            for(size_t i=0;i<h.size();i++)for(size_t j=i+1;j<h.size();j++){
                double d=h[j]-h[i],beats=std::round(d/period);
                if(beats>=1 && std::abs(d-beats*period)<0.020){xy+=d*beats;xx+=beats*beats;}
            }
            if(xx>0)period=xy/xx;
        }
        double re=0,im=0;
        for(double t:h){
            double angle=8*3.141592653589793*t/period;
            re+=std::cos(angle);im+=std::sin(angle);
        }
        double coherence=std::hypot(re,im)/h.size();
        if(coherence<0.42)return result;
        result.bpm=60/period;
        result.quality=(best>1.10&&coherence>0.80&&h.size()>=16)?2:1;
        return result;
    }
    void finish(Song& s){
        double start=0;
        while(start<s.duration){
            double end=std::min(start+16,s.duration);
            if(s.duration-end<6)end=s.duration;
            auto a=std::lower_bound(hits.begin(),hits.end(),start);
            auto b=std::lower_bound(a,hits.end(),end);
            s.tempos.push_back(fit(std::vector<double>(a,b),start));
            start=end;
        }
    }
};
