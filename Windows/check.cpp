#include "morph.h"
#include <cassert>
#include <cstdio>

bool same(const cursor::Shape& a,const cursor::Shape& b){
    if(a.radius!=b.radius||a.rim!=b.rim||a.rows.size()!=b.rows.size())return false;
    for(size_t i=0;i<a.rows.size();i++){
        auto& x=a.rows[i];auto& y=b.rows[i];
        if(x.y!=y.y||x.spans.size()!=y.spans.size())return false;
        for(size_t j=0;j<x.spans.size();j++)
            if(x.spans[j].left!=y.spans[j].left||x.spans[j].right!=y.spans[j].right)return false;
    }
    return true;
}
int main(){
    int pairs=0;
    for(auto& a:cursor::glyphs)for(auto& b:cursor::glyphs){
        if(&a==&b)continue;
        cursor::Transition change;
        assert(same(change.step(a,0,false),a.shape));
        assert(same(change.step(b,.1,false),a.shape));
        for(int f=1;f<=8;f++){
            auto& s=change.step(b,.1+f/60.,false);
            assert(!s.rows.empty()&&s.rim>1.99&&s.radius>0);
            if(a.id!=32512&&b.id!=32512)assert(s.radius<1.3&&s.rows.size()>1);
            for(auto& row:s.rows)for(auto& span:row.spans)
                assert(span.left<span.right&&std::isfinite(span.y));
        }
        assert(same(change.step(b,.3,false),b.shape));
        change.step(a,.31,false);
        auto mid=change.step(a,.38,false);
        assert(same(change.step(b,.39,false),mid));
        assert(same(change.step(a,.4,true),a.shape));
        pairs++;
    }
    printf("%d transitions passed\n",pairs);
}
