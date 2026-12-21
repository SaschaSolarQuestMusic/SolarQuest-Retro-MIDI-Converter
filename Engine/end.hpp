#pragma once
#include "retro.hpp"
// One pitch/gate fingerprint per 20 ms, independent of the monitor mix.
// Require a long, varied repeating passage. A repeated verse can still fool this.
struct EndDetector {
    std::vector<uint64_t> frames;
    int lastActive=0;
    // Allow one sample of timing jitter in either direction. A match needs
    // many distinct states and transitions, also across the intro boundary.
    double tolerantLoop(int n) const {
        constexpr int window=2250;
        int from=n-window;
        if(from<3000)return 0;
        int changes=0;
        for(int i=from+1;i<n;i++)changes+=frames[i]!=frames[i-1];
        if(changes<120)return 0;
        auto matches=[&](int i,int lag){
            int j=i-lag;
            return frames[i]==frames[j]||(j>0&&frames[i]==frames[j-1])||frames[i]==frames[j+1];
        };
        for(int lag=3000;lag<=from;lag++){
            int miss=0;
            for(int i=from;i<n&&miss<5;i+=53)miss+=!matches(i,lag);
            if(miss>=5)continue;
            miss=0;
            int moving=0, matched=0;
            for(int i=from;i<n&&miss<=90;i++){
                bool ok=matches(i,lag);
                miss+=!ok;
                if(frames[i]!=0){moving++;matched+=ok;}
            }
            if(miss>90||moving<300||matched<0.94*moving)continue;
            // Extend back to the earliest matching one-second block.
            int first=from;
            while(first>=lag+50){
                int faults=0;
                for(int i=first-50;i<first;i++)faults+=!matches(i,lag);
                if(faults>3)break;
                first-=50;
            }
            return first/50.;
        }
        return 0;
    }
    double add(uint64_t signature,bool active) {
        frames.push_back(signature);
        int n=int(frames.size());
        if(active)lastActive=n;
        if(lastActive && n-lastActive>=500)return (lastActive+100)/50.;
        if(n<4500||n%100)return 0;
        constexpr int window=1500;
        int from=n-window;
        std::set<uint64_t> variety(frames.begin()+from,frames.end());
        if(variety.size()<32)return 0;
        for(int lag=3000;lag<=from;lag++){
            if(frames[from]!=frames[from-lag]||frames[n-1]!=frames[n-1-lag])continue;
            int misses=0;
            for(int i=from;i<n&&misses<=30;i++)misses+=frames[i]!=frames[i-lag];
            if(misses<=30)return from/50.;
        }
        return n%250==0?tolerantLoop(n):0;
    }
};
