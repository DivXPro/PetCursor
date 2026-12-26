#pragma once
#include <algorithm>
#include <vector>
#include <cmath>

namespace cursor {
struct Span {float left,right,y;};
struct Row {float y;std::vector<Span> spans;};
struct Shape {
    std::vector<Row> rows;
    float radius=.45f,rim=2,dotWeight=0;
    float styledRadius(float diameter) const {
        return radius+dotWeight*(diameter*.5f-5);
    }
};
struct Glyph {
    unsigned id;
    Shape shape;
    Glyph(unsigned type,std::initializer_list<Span> lines):id(type){
        if(type==32512){shape.dotWeight=1;shape.radius=5;shape.rim=3;}
        for(auto line:lines){
            if(shape.rows.empty()||shape.rows.back().y!=line.y)shape.rows.push_back({line.y,{}});
            shape.rows.back().spans.push_back(line);
        }
    }
};
inline const Glyph glyphs[]={
#include "shapes.inc"
};
inline Shape blend(const Shape& a,const Shape& b,float t){
    auto mix=[t](float x,float y){return x*(1-t)+y*t;};
    Shape result;
    result.radius=std::max(mix(a.radius,b.radius),.45f+3*t*(1-t));
    result.rim=mix(a.rim,b.rim);
    result.dotWeight=mix(a.dotWeight,b.dotWeight);
    auto count=std::max(a.rows.size(),b.rows.size());
    result.rows.reserve(count);
    for(size_t i=0;i<count;i++){
        auto& l=a.rows[i*a.rows.size()/count];
        auto& r=b.rows[i*b.rows.size()/count];
        Row row{mix(l.y,r.y),{}};
        auto n=std::max(l.spans.size(),r.spans.size());
        row.spans.reserve(n);
        for(size_t j=0;j<n;j++){
            auto& u=l.spans[j*l.spans.size()/n];
            auto& v=r.spans[j*r.spans.size()/n];
            row.spans.push_back({mix(u.left,v.left),mix(u.right,v.right),row.y});
        }
        result.rows.push_back(std::move(row));
    }
    return result;
}
struct Transition {
    const Glyph* target=nullptr;
    Shape source,current;
    double start=0,duration=0;
    const Shape& step(const Glyph& next,double time,bool reduced){
        if(!target||reduced){
            target=&next;current=next.shape;duration=0;
        }else if(target!=&next){
            source=current;start=time;
            duration=next.id==32512?.14:(target->id==32512?.17:.15);
            target=&next;
        }
        if(duration>0){
            float t=float(std::clamp((time-start)/duration,0.,1.));
            if(t>=1){current=target->shape;duration=0;}
            else if(t>0)current=blend(source,target->shape,t*t*(3-2*t));
        }
        return current;
    }
};
}
