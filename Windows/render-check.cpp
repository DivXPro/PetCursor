#include "main.cpp"
#include <cassert>
int main(){
    GdiplusStartupInput input;
    ULONG_PTR token;
    assert(GdiplusStartup(&token,&input,nullptr)==Ok);
    assert(atlas.open(L"PetCursor.dat"));
    assert(surface.init());
    audio::audible=false;
    assert(!atlas.get(0,0,-1,0)&&!atlas.get(0,0,8,0));
    std::vector<double> times;
    unsigned directions=0;
    for(int pet=0;pet<12;pet++){
        coat=pet;
        Motion m;
        for(int i=0;i<720;i++){
            double start=now();
            double angle=(i<360?-i:i-720)*pi/30;
            POINT point={lround(500+220*sin(angle)),lround(400+160*cos(angle))};
            m.step(point,1+i/60.);
            assert(m.dir>=0&&m.dir<8);
            directions|=1u<<m.dir;
            assert(atlas.get(coat,m.clip,m.dir,m.index));
            {
                Bitmap frame(W,H,W*4,PixelFormat32bppPARGB,(BYTE*)surface.bits);
                Graphics g(&frame);
                g.Clear(Color(0,0,0,0));
                int id=(i/32)%cursorCount;
                auto& shape=transition.step(cursor::glyphs[id],1+times.size()/60.,false);
                drawCursor(g,shape,W/2,H/2,transition.duration==0?id:-1);
                drawPet(g,m.clip,m.dir,m.index,96,32,192,168);
                assert(g.GetLastStatus()==Ok);
            }
            times.push_back((now()-start)*1000);
        }
    }
    assert(directions==255);
    std::sort(times.begin(),times.end());
    printf("%zu frames, CPU render ms median %.3f p95 %.3f p99 %.3f max %.3f\n",
        times.size(),times[times.size()/2],times[times.size()*95/100],times[times.size()*99/100],times.back());
    for(auto* image:cursorImages)delete image;
    surface.close();atlas.close();GdiplusShutdown(token);
}
