#include "main.cpp"
#define REQUIRE(expr) do { if(!(expr)){fprintf(stderr,"Failure at %d: %s\n",__LINE__,#expr);return 1;} } while(0)
int main(){
    GdiplusStartupInput input;
    ULONG_PTR token;
    REQUIRE(GdiplusStartup(&token,&input,nullptr)==Ok);
    REQUIRE(atlas.open(L"PetCursor.dat"));
    REQUIRE(surface.init());
    audio::audible=false;
    REQUIRE(gpu.init());
    printf("D3D11 software=%d\n",gpu.software);
    // Deliberately offset the follower. At impact the paw must cover the hotspot.
    POINT target={W/2,H/2};
    for(int clip=8;clip<=10;clip++)for(int dir=0;dir<8;dir++){
        Bitmap frame(W,H,PixelFormat32bppPARGB);
        {
            Graphics g(&frame);
            g.Clear(Color(0,0,0,0));
            drawPet(g,clip,dir,0,40,65,192,168,float(dir*pi/4),.16f/atlas.clips[clip].duration,&target);
        }
        Color pixel;
        REQUIRE(!renderFailed&&frame.GetPixel(target.x,target.y,&pixel)==Ok&&pixel.GetA()>200);
    }
    printf("24 paw contact checks passed\n");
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
            REQUIRE(m.dir>=0&&m.dir<8);
            directions|=1u<<m.dir;

            {
                Bitmap frame(W,H,W*4,PixelFormat32bppPARGB,(BYTE*)surface.bits);
                Graphics g(&frame);
                g.Clear(Color(0,0,0,0));
                int id=(i/32)%cursorCount;
                auto& shape=transition.step(cursor::glyphs[id],1+times.size()/60.,false);
                drawCursor(g,shape,W/2,H/2,transition.duration==0?id:-1);
                drawPet(g,m.clip,m.dir,m.index,96,32,192,168,m.yaw-pi/2,m.phase/atlas.clips[m.clip].duration);
                REQUIRE(!renderFailed&&g.GetLastStatus()==Ok);
            }
            times.push_back((now()-start)*1000);
        }
    }
    REQUIRE(directions==255);
    std::sort(times.begin(),times.end());
    printf("%zu frames, CPU render ms median %.3f p95 %.3f p99 %.3f max %.3f\n",
        times.size(),times[times.size()/2],times[times.size()*95/100],times[times.size()*99/100],times.back());
    gpu.nonblocking=true;
    times.clear();
    timeBeginPeriod(1);
    double epoch=now();
    for(int i=0;i<660;i++){
        coat=i/60;
        double remaining=epoch+i/60.-now();
        if(remaining>.001)Sleep(DWORD(remaining*1000));
        double start=now();
        {
            Bitmap frame(W,H,W*4,PixelFormat32bppPARGB,(BYTE*)surface.bits);
            Graphics g(&frame);
            g.Clear(Color(0,0,0,0));
            drawPet(g,2,0,0,96,32,192,168,i*.06f,fmodf(i/26.f,1.f));
        }
        REQUIRE(!renderFailed);
        times.push_back((now()-start)*1000);
    }
    timeEndPeriod(1);
    std::sort(times.begin(),times.end());
    auto& pixels=gpu.targets[0].pixels;
    REQUIRE(std::count_if(pixels.begin(),pixels.end(),[](BYTE x){return x>0;})>100);
    printf("Async completed %u/660 in %.2fs; UI ms median %.3f p95 %.3f p99 %.3f\n",
        gpu.completed,now()-epoch,times[330],times[627],times[653]);
    for(auto* image:cursorImages)delete image;
    surface.close();atlas.close();GdiplusShutdown(token);
}
