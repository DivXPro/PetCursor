#include "headers.h"


const bool chinese=PRIMARYLANGID(GetUserDefaultUILanguage())==LANG_CHINESE;
const wchar_t* ui(const wchar_t* zh,const wchar_t* en){return chinese?zh:en;}
const wchar_t* pets[]={
    ui(L"黑猫",L"Black Cat"),ui(L"橘猫",L"Tabby"),ui(L"奶牛猫",L"Tuxedo"),
    ui(L"三花猫",L"Calico"),ui(L"暹罗猫",L"Siamese"),ui(L"灰虎斑",L"Smoke"),
    ui(L"赤狐",L"Fox"),ui(L"白兔",L"Bunny"),ui(L"棕熊",L"Bear"),
    ui(L"小狗",L"Puppy"),ui(L"圣诞猫",L"Santa Cat"),ui(L"青蛙",L"Frog")
};
#include "morph.h"
#include <mmsystem.h>
#include <commdlg.h>
#include "sounds.inc"

constexpr double pi=3.14159265359;
constexpr int W=384,H=320;
constexpr wchar_t runKey[]=L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
const wchar_t* labels[]={ui(L"待机",L"Idle"),ui(L"行走",L"Walk"),ui(L"奔跑",L"Run"),ui(L"坐下",L"Sit"),ui(L"加载",L"Loading"),ui(L"趴下",L"Lie"),ui(L"睡觉",L"Sleep"),ui(L"醒来",L"Wake"),ui(L"左爪",L"Left"),ui(L"右爪",L"Right"),ui(L"双爪",L"Both"),ui(L"转圈摔倒",L"Spin"),ui(L"呼噜转身",L"Purr"),ui(L"伸展",L"Stretch"),ui(L"喵叫",L"Meow"),ui(L"翻滚",L"Roll")};
struct Clip {unsigned count;float duration;};
#include "gpu.h"
HWND overlay,preview;
NOTIFYICONDATAW tray{};
UINT taskbar;
wchar_t exe[MAX_PATH],quoted[MAX_PATH+4];
bool enabled=false,changed=false,paused=false;
int coat=0,selected=1,direction=6;

void restore();
bool renderFailed=false;
void drawPet(Graphics& g,int clip,int dir,int index,int x,int y,int w,int h,float heading=NAN,float phase=NAN,const POINT* target=nullptr){
    if(!std::isfinite(heading))heading=(dir-2)*pi/4;
    if(!std::isfinite(phase))phase=float(index)/atlas.clips[clip].count;
    if(coat==11){
        auto state=g.Save();
        constexpr float duration[]={4,.625f,1/2.6f,4,3.2f,2.1f,3.6f,.9f,.42f,.42f,.5f,2.6f,2,1.3f,1.1f,.64f};
        float scale=w/288.f,t=phase*duration[clip]+(clip==6?1:0);
        float wave=sinf(phase*2*pi),left=cosf(heading)<=0?1:-1;
        float dx=0,lift=0,angle=0,sx=1,sy=1;
        switch(clip){
        case 1: lift=fabsf(wave)*9;angle=wave*.12f;sy+=sinf(phase*4*pi)*.05f;sx=2-sy;break;
        case 2: lift=fabsf(wave)*16;angle=left*.2f+wave*.08f;sy+=fabsf(wave)*.1f;sx=2-sy;break;
        case 4: angle=sinf(t*3)*.15f;break;
        case 5: case 6:{
            float k=fminf(1,t*2);
            sy+=sinf(t*1.6f)*.03f-.28f*k;sx+=.14f*k;break;
        }
        case 7: case 13: sx+=sinf(fminf(1,t)*pi)*.22f;sy=2-sx;break;
        case 8: case 9: case 10:{
            float k=t<.07f?t/.07f:fmaxf(0,1-(t-.07f)/.3f);
            sy-=.25f*k;sx+=.2f*k;angle=left*.18f*k;break;
        }
        case 11:
            angle=t<.8f?t/.8f*4*pi:pi*.5f*left*fminf(1,fmaxf(0,(2.6f-t)*3));
            lift=t<.8f?8:0;break;
        case 12: angle=sinf(t*12)*.12f;dx=sinf(t*40)*.8f;break;
        case 14: sy+=sinf(fminf(1,t)*pi)*.14f;sx=2-sy;break;
        case 15: angle=t*5*left;break;
        default: sy+=sinf(t*2.4f)*.025f;sx=2-sy;
        }
        bool spin=clip==11||clip==15;
        g.TranslateTransform(x+w*.5f,y+h*128.f/168);
        g.ScaleTransform(scale,scale);
        SolidBrush shadow(Color(33,0,0,0));
        g.FillEllipse(&shadow,2.f-28*sx,-8.f,60*sx,16.f);
        g.TranslateTransform(dx,-lift-(spin?78*.42f:0));
        g.RotateTransform(-angle*180/pi);
        g.ScaleTransform(sx,sy);
        g.DrawImage(atlas.frog.get(),-39.f,spin?-39.f:-62.4f,78.f,78.f);
        g.Restore(state);
    }else if(!gpu.render(g,coat,clip,heading,phase,x,y,w,h,target)){
        renderFailed=true;
        if(changed){restore();changed=false;}
        PostQuitMessage(1);
    }
}
double clockTime=0,rate=1;
double now(){
    static const double frequency=[](){LARGE_INTEGER n;QueryPerformanceFrequency(&n);return double(n.QuadPart);}();
    LARGE_INTEGER time;QueryPerformanceCounter(&time);
    return time.QuadPart/frequency;
}

namespace audio {
    constexpr wchar_t key[]=L"Software\\PetCursor";
    enum Sound { Paw,Meow,Roll,Fall,Purr,Drop };
    bool audible=true,menuOpen=false;
    double lastPaw=-1;
    void load(){
        DWORD value=1,size=sizeof value;
        if(RegGetValueW(HKEY_CURRENT_USER,key,L"Sound",RRF_RT_REG_DWORD,nullptr,&value,&size)==ERROR_SUCCESS)
            audible=value!=0;
    }
    void stop(){PlaySoundW(nullptr,nullptr,0);}
    void play(Sound sound){
        if(!audible||menuOpen)return;
        if(sound==Paw){
            if(now()-lastPaw<.15)return;
            lastPaw=now();
        }
        PlaySoundA(samples[sound],nullptr,SND_MEMORY|SND_ASYNC|SND_NODEFAULT);
    }
    void toggle(){
        audible=!audible;
        DWORD value=audible;
        RegSetKeyValueW(HKEY_CURRENT_USER,key,L"Sound",REG_DWORD,&value,sizeof value);
        if(audible)play(Meow);else stop();
        InvalidateRect(preview,nullptr,FALSE);
    }
    void clip(int id){
        stop();
        switch(id){
            case 8:case 9:case 10:play(Paw);break;
            case 11:play(Fall);break;
            case 12:play(Purr);break;
            case 13:play(Drop);break;
            case 14:play(Meow);break;
            case 15:play(Roll);break;
        }
    }
}

#include "update.h"
HANDLE activeDot=nullptr,watcher=nullptr,heartbeat=nullptr,ready=nullptr;
HANDLE eventFor(const wchar_t* kind,DWORD pid,bool manual){
    wchar_t name[96];
    swprintf(name,96,L"Local\\PetCursor-%ls-%lu",kind,pid);
    return CreateEventW(nullptr,manual,FALSE,name);
}
void restore(){
    if(SystemParametersInfoW(SPI_SETCURSORS,0,nullptr,0)&&activeDot)ResetEvent(activeDot);
}
int monitor(DWORD pid){
    HANDLE parent=OpenProcess(SYNCHRONIZE,FALSE,pid);
    activeDot=eventFor(L"active",pid,true);
    heartbeat=eventFor(L"tick",pid,false);
    ready=eventFor(L"ready",pid,true);
    if(!parent||!activeDot||!heartbeat||!ready)return 1;
    HANDLE handles[]={parent,heartbeat};
    SetEvent(ready);
    for(;;){
        DWORD result=WaitForMultipleObjects(2,handles,FALSE,3000);
        if(result==WAIT_OBJECT_0+1)continue;
        if(WaitForSingleObject(activeDot,0)==WAIT_OBJECT_0)restore();
        if(result!=WAIT_TIMEOUT)break;
    }
    return 0;
}
bool watch(){
    if(watcher&&WaitForSingleObject(watcher,0)==WAIT_TIMEOUT)return true;
    if(watcher)CloseHandle(watcher);
    watcher=nullptr;
    DWORD pid=GetCurrentProcessId();
    if(!activeDot)activeDot=eventFor(L"active",pid,true);
    if(!heartbeat)heartbeat=eventFor(L"tick",pid,false);
    if(!ready)ready=eventFor(L"ready",pid,true);
    if(!activeDot||!heartbeat||!ready)return false;
    ResetEvent(ready);
    wchar_t command[MAX_PATH+64];
    swprintf(command,MAX_PATH+64,L"%ls --restore %lu",quoted,pid);
    STARTUPINFOW si={};si.cb=sizeof si;
    PROCESS_INFORMATION proc={};
    if(!CreateProcessW(exe,command,nullptr,nullptr,FALSE,0,nullptr,nullptr,&si,&proc))return false;
    CloseHandle(proc.hThread);
    watcher=proc.hProcess;
    return WaitForSingleObject(ready,2000)==WAIT_OBJECT_0;
}
constexpr size_t cursorCount=sizeof(cursor::glyphs)/sizeof(cursor::glyphs[0]);
HCURSOR handles[cursorCount]={};
cursor::Transition transition;
BOOL animate=TRUE;
bool installCursors(){
    if(!watch())return false;
    SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION,0,&animate,0);
    BYTE mask[128],ink[128]={};memset(mask,255,sizeof mask);
    SetEvent(activeDot);
    for(size_t i=0;i<cursorCount;i++){
        auto id=cursor::glyphs[i].id;
        HCURSOR blank=CreateCursor(GetModuleHandleW(nullptr),0,0,32,32,mask,ink);
        if(!blank||!SetSystemCursor(blank,id)){restore();return false;}
        handles[i]=LoadCursorW(nullptr,MAKEINTRESOURCEW(id));
        if(!handles[i]){restore();return false;}
        for(size_t j=0;j<i;j++)if(handles[i]==handles[j]){restore();return false;}
    }
    transition.target=nullptr;
    return true;
}
Bitmap* cursorImages[cursorCount]={};
namespace dotStyle {
    DWORD diameter=10;
    COLORREF color=0;
    bool dragging=false;
    void load(){
        DWORD size=sizeof(DWORD),value;
        if(!RegGetValueW(HKEY_CURRENT_USER,audio::key,L"DotDiameter",RRF_RT_REG_DWORD,nullptr,&value,&size))
            diameter=std::clamp(value,4UL,24UL);
        size=sizeof(DWORD);
        if(!RegGetValueW(HKEY_CURRENT_USER,audio::key,L"DotColor",RRF_RT_REG_DWORD,nullptr,&value,&size))
            color=value&0xffffff;
    }
    void update(bool save){
        for(size_t i=0;i<cursorCount;i++)if(cursor::glyphs[i].id==32512){
            delete cursorImages[i];
            cursorImages[i]=nullptr;
        }
        InvalidateRect(preview,nullptr,FALSE);
        if(save){
            RegSetKeyValueW(HKEY_CURRENT_USER,audio::key,L"DotDiameter",REG_DWORD,&diameter,sizeof diameter);
            RegSetKeyValueW(HKEY_CURRENT_USER,audio::key,L"DotColor",REG_DWORD,&color,sizeof color);
        }
    }
    void drag(int x){
        diameter=4+(std::clamp(x-302,0,120)+3)/6;
        update(false);
    }
    void pick(){
        static COLORREF custom[16]={};
        CHOOSECOLORW dialog={sizeof(CHOOSECOLORW)};
        dialog.hwndOwner=preview;
        dialog.rgbResult=color;
        dialog.lpCustColors=custom;
        dialog.Flags=CC_RGBINIT|CC_FULLOPEN;
        if(ChooseColorW(&dialog)){color=dialog.rgbResult;update(true);}
    }
}
void rasterCursor(Graphics&,const cursor::Shape&,float,float);
void drawCursor(Graphics& g,const cursor::Shape& shape,float x,float y,int id){
    if(id<0){rasterCursor(g,shape,x,y);return;}
    auto& image=cursorImages[id];
    if(!image){
        image=new Bitmap(80,80,PixelFormat32bppPARGB);
        Graphics canvas(image);
        canvas.Clear(Color(0,0,0,0));
        rasterCursor(canvas,shape,40,40);
    }
    g.DrawImage(image,int(x)-40,int(y)-40,80,80);
}
void pointer(Graphics& g,POINT pos,double t,POINT& target){
    if(!changed)return;
    CURSORINFO info={sizeof(CURSORINFO)};
    if(!GetCursorInfo(&info)){restore();changed=false;return;}
    if(info.flags!=CURSOR_SHOWING)return;
    size_t i=0;
    while(i<cursorCount&&handles[i]!=info.hCursor)i++;
    if(i==cursorCount){transition.target=nullptr;return;}
    auto& shape=transition.step(cursor::glyphs[i],t,!animate);
    target={info.ptScreenPos.x-pos.x,info.ptScreenPos.y-pos.y};
    drawCursor(g,shape,float(target.x),float(target.y),transition.duration==0?int(i):-1);
}
void rasterCursor(Graphics& g,const cursor::Shape& shape,float x,float y){
    g.SetSmoothingMode(SmoothingModeAntiAlias);
    for(int pass=0;pass<2;pass++){
        float weight=shape.dotWeight;
        float r=shape.styledRadius(float(dotStyle::diameter))+(pass?0:shape.rim);
        auto rgb=dotStyle::color;
        Color fill(BYTE(weight*GetRValue(rgb)),BYTE(weight*GetGValue(rgb)),BYTE(weight*GetBValue(rgb)));
        bool light=299*GetRValue(rgb)+587*GetGValue(rgb)+114*GetBValue(rgb)>165000;
        BYTE edge=BYTE(255-(light?215*weight:0));
        SolidBrush brush(pass?fill:Color(edge,edge,edge));
        GraphicsPath path(FillModeWinding);
        for(auto& row:shape.rows)for(auto& span:row.spans){
            float a=x+span.left,b=x+span.right,top=y+row.y-r;
            path.StartFigure();
            path.AddArc(a-r,top,2*r,2*r,90.f,180.f);
            path.AddArc(b-r,top,2*r,2*r,270.f,180.f);
            path.CloseFigure();
        }
        g.FillPath(&brush,&path);
    }
}

struct Motion {
    double x=0,y=0,yaw=-pi/4,last=0,moved=0,click=-10,phase=0;
    POINT prev{};
    int button=0,clip=0,dir=7,index=0;
    bool down[3]={};
    void step(POINT p,double t){
        double dt=std::clamp(t-last,0.,.06);
        if(!last){x=p.x+28;y=p.y-11;prev=p;moved=t;}
        last=t;
        double vx=p.x-prev.x,vy=p.y-prev.y;
        double speed=hypot(vx,vy)/std::max(dt,.001);
        if(vx||vy)moved=t;
        prev=p;
        int keys[]={VK_LBUTTON,VK_RBUTTON,VK_MBUTTON};
        for(int i=0;i<3;i++){
            bool pressed=(GetAsyncKeyState(keys[i])&0x8000)!=0;
            if(pressed&&!down[i]){click=moved=t;button=i;
                if(GetAncestor(WindowFromPoint(p),GA_ROOT)!=preview)audio::play(audio::Paw);}
            down[i]=pressed;
        }
        double idle=t-moved,dx=p.x-x,dy=(p.y-y)/.375;
        double aim=idle>.5?-pi/4:atan2(dx+vx*2,dy+vy*4);
        double err=remainder(aim-yaw,2*pi);
        yaw=remainder(yaw+std::clamp(err*(1-exp(-dt*18)),-dt*14,dt*14),2*pi);
        double gap=22+std::min(32.,speed*.025);
        double follow=1-exp(-dt*(idle>.5?12:26));
        x+=(dx-sin(yaw)*gap)*follow;
        y+=(dy-cos(yaw)*gap)*.375*follow;
        dir=(int(lround(yaw*4/pi))%8+8)%8;
        int next=t-click<atlas.clips[8+button].duration?8+button:idle>40?6:idle>6?3:speed>185?2:speed>9||fabs(err)>.15?1:0;
        if(next!=clip){phase=0;clip=next;}
        if(clip>=8&&clip<=10){
            double align=1-exp(-dt*45);
            x+=(p.x-x-sin(yaw)*22)*align;
            y+=(p.y-y-cos(yaw)*9.24+1)*align;
        }
        auto c=atlas.clips[clip];
        phase=clip>=8&&clip<=10?t-click:fmod(phase+dt,c.duration);
        index=int(phase*c.count/c.duration)%c.count;
    }
} motion;
struct Surface {
    HDC dc=nullptr; HBITMAP bmp=nullptr; HGDIOBJ old=nullptr; void* bits=nullptr;
    bool init(){
        BITMAPINFO info={};info.bmiHeader={sizeof(BITMAPINFOHEADER),W,-H,1,32,BI_RGB};
        dc=CreateCompatibleDC(nullptr);
        bmp=CreateDIBSection(dc,&info,DIB_RGB_COLORS,&bits,nullptr,0);
        if(!bmp||!dc)return false;
        old=SelectObject(dc,bmp);return true;
    }
    void draw(){
        if(changed){
            if(WaitForSingleObject(watcher,0)!=WAIT_TIMEOUT||WaitForSingleObject(activeDot,0)!=WAIT_OBJECT_0){
                restore();changed=false;
            }else SetEvent(heartbeat);
        }
        POINT p;if(!GetCursorPos(&p)){if(changed)restore();changed=false;return;}
        double time=now();
        motion.step(p,time);
        POINT pos={p.x-W/2,p.y-H/2},src={};


        {
            Bitmap frame(W,H,W*4,PixelFormat32bppPARGB,(BYTE*)bits);
            Graphics g(&frame);g.Clear(Color(0,0,0,0));
            POINT target={p.x-pos.x,p.y-pos.y};
            pointer(g,pos,time,target);
            drawPet(g,motion.clip,motion.dir,motion.index,int(lround(motion.x))-pos.x-96,int(lround(motion.y))-pos.y-128,192,168,motion.yaw-pi/2,motion.phase/atlas.clips[motion.clip].duration,&target);
        }

        SIZE size={W,H};
        BLENDFUNCTION blend={AC_SRC_OVER,0,255,AC_SRC_ALPHA};
        if(!UpdateLayeredWindow(overlay,nullptr,&pos,&size,dc,&src,0,&blend,ULW_ALPHA)&&changed){
            restore();changed=false;
        }
    }
    void close(){SelectObject(dc,old);DeleteObject(bmp);DeleteDC(dc);}
} surface;

bool startup(){
    wchar_t buf[MAX_PATH+4]={};DWORD length=sizeof buf;
    return RegGetValueW(HKEY_CURRENT_USER,runKey,L"PetCursor",RRF_RT_REG_SZ,nullptr,buf,&length)==ERROR_SUCCESS&&!_wcsicmp(buf,quoted);
}
void changeStartup(){
    HKEY key;
    if(RegCreateKeyExW(HKEY_CURRENT_USER,runKey,0,nullptr,0,KEY_SET_VALUE,nullptr,&key,nullptr)!=ERROR_SUCCESS)return;
    auto error=startup()?RegDeleteValueW(key,L"PetCursor"):RegSetValueExW(key,L"PetCursor",0,REG_SZ,(BYTE*)quoted,(wcslen(quoted)+1)*sizeof(wchar_t));
    RegCloseKey(key);
    if(error)MessageBoxW(nullptr,ui(L"无法更改登录启动项",L"Could not change Launch at Login"),L"PetCursor",MB_OK);
}
void enable(bool on){
    if(on==enabled)return;
    enabled=on;
    if(on){motion.last=0;surface.draw();ShowWindow(overlay,SW_SHOWNOACTIVATE);changed=installCursors();surface.draw();}
    else {audio::stop();if(changed)restore();changed=false;ShowWindow(overlay,SW_HIDE);}
}
HMENU petMenu(){
    HMENU m=CreatePopupMenu();
    for(int i=0;i<12;i++)AppendMenuW(m,MF_STRING|(i==coat?MF_CHECKED:0),100+i,pets[i]);
    return m;
}
void choosePet(int result){
    if(result<100||result>=112)return;
    coat=result-100;
    RegSetKeyValueW(HKEY_CURRENT_USER,audio::key,L"Pet",REG_DWORD,&coat,sizeof coat);
    InvalidateRect(preview,nullptr,FALSE);
}
void menu(){
    HMENU m=CreatePopupMenu();
    AppendMenuW(m,MF_STRING,1,enabled?ui(L"还原系统光标",L"Restore System Cursor"):ui(L"开启宠物效果",L"Enable Pet Effects"));
    AppendMenuW(m,MF_POPUP,(UINT_PTR)petMenu(),ui(L"选择宠物",L"Choose Pet"));
    AppendMenuW(m,MF_STRING,2,ui(L"打开预览",L"Open Preview"));
    AppendMenuW(m,MF_STRING|(audio::audible?MF_CHECKED:0),5,ui(L"宠物音效",L"Pet Sounds"));
    AppendMenuW(m,MF_STRING|(startup()?MF_CHECKED:0),3,ui(L"开机自启动",L"Launch at Login"));
    AppendMenuW(m,MF_STRING|(updates::worker?MF_GRAYED:0),6,updates::worker?ui(L"正在检查更新…",L"Checking for Updates…"):ui(L"检查更新…",L"Check for Updates…"));
    AppendMenuW(m,MF_STRING|(updates::automatic?MF_CHECKED:0),7,ui(L"自动更新",L"Automatic Updates"));
    AppendMenuW(m,MF_SEPARATOR,0,nullptr);
    AppendMenuW(m,MF_STRING,4,ui(L"退出 PetCursor",L"Quit PetCursor"));
    POINT p;GetCursorPos(&p);SetForegroundWindow(overlay);
    audio::menuOpen=true;
    int result=TrackPopupMenu(m,TPM_RETURNCMD|TPM_RIGHTBUTTON,p.x,p.y,0,overlay,nullptr);
    DestroyMenu(m);
    audio::menuOpen=false;
    choosePet(result);
    if(result==5)audio::toggle();
    if(result==6)updates::check(true);
    if(result==7)updates::toggle();
    if(result==1)enable(!enabled);
    if(result==2){ShowWindow(preview,SW_RESTORE);SetForegroundWindow(preview);}
    if(result==3)changeStartup();
    if(result==4)PostQuitMessage(0);
}

std::unique_ptr<Bitmap> strip;
int stripKey=-1;
void paint(HWND h){
    PAINTSTRUCT ps;HDC target=BeginPaint(h,&ps);
    Bitmap canvas(960,620,PixelFormat32bppPARGB);
    {
        Graphics g(&canvas);g.Clear(Color(235,235,235));g.SetSmoothingMode(SmoothingModeAntiAlias);
        SolidBrush ink(Color(24,24,24)),gold(Color(237,185,67)),white(Color(250,250,247));
        FontFamily family(L"Microsoft YaHei UI");
        Font title(&family,23,FontStyleBold,UnitPixel),font(&family,15,FontStyleRegular,UnitPixel);
        StringFormat format;format.SetAlignment(StringAlignmentCenter);format.SetLineAlignment(StringAlignmentCenter);
        auto button=[&](int x,int y,int w,const wchar_t* text,bool active){
            auto brush=active?&gold:&white;
            g.FillEllipse(brush,x,y,40,40);g.FillRectangle(brush,x+20,y,w-40,40);g.FillEllipse(brush,x+w-40,y,40,40);
            g.DrawString(text,-1,&font,RectF(x,y,w,40),&format,&ink);
        };
        g.DrawString(L"PetCursor",-1,&title,PointF(30,27),&ink);
        g.DrawString(ui(L"圆点",L"Dot"),-1,&font,RectF(178,22,48,40),&format,&ink);
        SolidBrush swatch(Color(GetRValue(dotStyle::color),GetGValue(dotStyle::color),GetBValue(dotStyle::color)));
        g.FillEllipse(&white,230,24,36,36);
        g.FillEllipse(&swatch,234,28,28,28);
        int thumb=302+6*(dotStyle::diameter-4);
        g.FillRectangle(&white,302,39,120,6);
        g.FillRectangle(&gold,302,39,thumb-302,6);
        g.FillEllipse(&ink,thumb-8,34,16,16);
        g.FillEllipse(&white,thumb-5,37,10,10);
        rasterCursor(g,cursor::glyphs[0].shape,454,42);
        button(477,22,66,ui(L"重置",L"Reset"),false);
        button(555,22,130,audio::audible?ui(L"音效已开启",L"Sound On"):ui(L"音效已关闭",L"Sound Off"),audio::audible);
        button(700,22,210,pets[coat],true);
        g.FillEllipse(&white,75,354,342,118);
        auto c=atlas.clips[selected];
        int index=int(clockTime*c.count/c.duration)%c.count;
        drawPet(g,selected,direction,index,6,93,480,420,NAN,paused?NAN:float(clockTime/c.duration));
        for(int i=0;i<16;i++)button(480+i%4*114,105+i/4*53,106,labels[i],selected==i);
        button(480,340,94,ui(L"上一帧",L"Previous"),false);button(587,340,94,paused?ui(L"播放",L"Play"):ui(L"暂停",L"Pause"),paused);
        button(694,340,94,ui(L"下一帧",L"Next"),false);
        wchar_t text[32];swprintf(text,32,L"%d / %u",index+1,c.count);
        g.DrawString(text,-1,&font,RectF(800,340,100,40),&format,&ink);
        const wchar_t* dirs[]={ui(L"下",L"S"),ui(L"右下",L"SE"),ui(L"右",L"E"),ui(L"右上",L"NE"),ui(L"上",L"N"),ui(L"左上",L"NW"),ui(L"左",L"W"),ui(L"左下",L"SW")};
        for(int i=0;i<8;i++)button(480+i%4*72,413+i/4*48,66,dirs[i],direction==i);
        button(790,413,115,rate==1?L"1 ×":rate==.5?L"0.5 ×":L"0.25 ×",false);
        button(790,461,115,enabled?ui(L"还原光标",L"Restore"):ui(L"开启宠物",L"Enable Pet"),enabled);
        int key=coat*128+selected*8+direction;
        if(!strip||stripKey!=key){
            strip.reset(new Bitmap(960,110,PixelFormat32bppPARGB));
            Graphics film(strip.get());
            film.Clear(Color(0,0,0,0));
            for(int i=0;i<12;i++){
                int j=i*(c.count-1)/11;
                drawPet(film,selected,direction,j,80*i-19,0,118,103);
            }
            stripKey=key;
        }
        g.DrawImage(strip.get(),0,510,960,110);
    }
    {Graphics screen(target);screen.DrawImage(&canvas,0,0,960,620);}
    EndPaint(h,&ps);
}
void choose(int x,int y){
    auto hit=[&](int a,int b,int w){return x>=a&&x<a+w&&y>=b&&y<b+40;};
    if(hit(228,22,40)){dotStyle::pick();return;}
    if(hit(290,22,145)){
        SetCapture(preview);
        dotStyle::dragging=true;
        dotStyle::drag(x);
        return;
    }
    if(hit(477,22,66)){dotStyle::diameter=10;dotStyle::color=0;dotStyle::update(true);return;}
    if(hit(555,22,130))audio::toggle();
    if(hit(700,22,210)){
        POINT p;GetCursorPos(&p);
        HMENU m=petMenu();
        choosePet(TrackPopupMenu(m,TPM_RETURNCMD,p.x,p.y,0,preview,nullptr));
        DestroyMenu(m);
    }
    for(int i=0;i<16;i++)if(hit(480+i%4*114,105+i/4*53,106)){selected=i;clockTime=0;paused=false;audio::clip(i);}
    for(int i=0;i<8;i++)if(hit(480+i%4*72,413+i/4*48,66))direction=i;
    if(hit(790,413,115))rate=rate==1?.5:rate==.5?.25:1;
    if(hit(790,461,115))enable(!enabled);
    auto c=atlas.clips[selected];
    int frame=int(clockTime*c.count/c.duration)%c.count;
    if(hit(587,340,94)){paused=!paused;if(paused)audio::stop();else audio::clip(selected);}
    else if(hit(480,340,94)||hit(694,340,94)||y>=520){
        frame=y>=520?(x/80)*(c.count-1)/11:(frame+c.count+(x<580?-1:1))%c.count;
        audio::stop();paused=true;clockTime=(frame+.01)*c.duration/c.count;
    }
    InvalidateRect(preview,nullptr,FALSE);
}
LRESULT CALLBACK proc(HWND h,UINT msg,WPARAM w,LPARAM l){
    if(taskbar&&msg==taskbar&&h==overlay){Shell_NotifyIconW(NIM_ADD,&tray);return 0;}
    switch(msg){
    case WM_APP+1:{
        static bool skipRelease=false;
        if(l==WM_LBUTTONDBLCLK){
            KillTimer(h,2);
            skipRelease=true;
            ShowWindow(preview,SW_RESTORE);
            SetForegroundWindow(preview);
        }else if(l==WM_LBUTTONUP){
            if(!skipRelease)SetTimer(h,2,GetDoubleClickTime(),nullptr);
            skipRelease=false;
        }else if(l==WM_RBUTTONUP){
            KillTimer(h,2);
            menu();
        }
        return 0;
    }
    case WM_TIMER:{
        if(w==2){KillTimer(h,2);menu();return 0;}
        static double prev=now(),lastPaint=0,lastDraw=-1;
        double t=now();
        if(t-lastDraw<.008)return 0;
        lastDraw=t;
        updates::tick();
        if(enabled)surface.draw();
        if(IsWindowVisible(preview)&&!IsIconic(preview)){
            if(!paused)clockTime=fmod(clockTime+std::min(.1,t-prev)*rate,atlas.clips[selected].duration);
            if(!paused&&t-lastPaint>.032){InvalidateRect(preview,nullptr,FALSE);lastPaint=t;}
        }
        prev=t;return 0;
    }
    case WM_PAINT:if(h==preview){paint(h);return 0;}break;
    case WM_MOUSEMOVE:
        if(h==preview&&dotStyle::dragging)dotStyle::drag(short(LOWORD(l)));
        break;
    case WM_LBUTTONUP:
        if(h==preview&&dotStyle::dragging){dotStyle::drag(short(LOWORD(l)));ReleaseCapture();}
        break;
    case WM_CAPTURECHANGED:
        if(h==preview&&dotStyle::dragging){dotStyle::dragging=false;dotStyle::update(true);}
        break;
    case WM_LBUTTONDOWN:if(h==preview)choose(LOWORD(l),HIWORD(l));return 0;
    case WM_CLOSE:if(h==preview){audio::stop();ShowWindow(h,SW_HIDE);}else PostQuitMessage(0);return 0;
    case WM_ENDSESSION:if(w&&changed)restore();break;
    }
    return DefWindowProcW(h,msg,w,l);
}
int WINAPI wWinMain(HINSTANCE instance,HINSTANCE,LPWSTR args,int){
    if(!wcsncmp(args,L"--restore ",10))return monitor(wcstoul(args+10,nullptr,10));
    HANDLE mutex=CreateMutexW(nullptr,FALSE,L"Local\\PetCursorDesktopV1");
    if(!mutex||GetLastError()==ERROR_ALREADY_EXISTS)return 0;
    DWORD pet=0,lengthPet=sizeof pet;
    if(RegGetValueW(HKEY_CURRENT_USER,audio::key,L"Pet",RRF_RT_REG_DWORD,nullptr,&pet,&lengthPet)==ERROR_SUCCESS&&pet<12)coat=pet;
    audio::load();dotStyle::load();updates::init();
    SetProcessDPIAware();
    if(GetModuleFileNameW(nullptr,exe,MAX_PATH)>=MAX_PATH)return 1;
    swprintf(quoted,MAX_PATH+4,L"\"%ls\"",exe);
    wchar_t path[MAX_PATH+24];wcscpy(path,exe);wcscpy(wcsrchr(path,L'\\')+1,L"PetCursor.dat");
    GdiplusStartupInput input;ULONG_PTR token;
    if(GdiplusStartup(&token,&input,nullptr)!=Ok||!gpu.init())return 1;
    if(!atlas.open(path)){MessageBoxW(nullptr,ui(L"请将 PetCursor.exe 和 PetCursor.dat 解压到同一目录。",L"Extract PetCursor.exe and PetCursor.dat into the same folder."),L"PetCursor",MB_OK);return 1;}
    if(!surface.init())return 1;
    WNDCLASSW cls={};cls.lpfnWndProc=proc;cls.hInstance=instance;cls.lpszClassName=L"PetCursor";
    cls.hCursor=LoadCursorW(nullptr,IDC_ARROW);cls.hIcon=LoadIconW(nullptr,IDI_APPLICATION);
    HICON catIcon=(HICON)LoadImageW(instance,MAKEINTRESOURCEW(101),IMAGE_ICON,32,32,0);
    if(catIcon)cls.hIcon=catIcon;
    if(!RegisterClassW(&cls))return 1;
    overlay=CreateWindowExW(WS_EX_TOPMOST|WS_EX_NOACTIVATE|WS_EX_TOOLWINDOW|WS_EX_LAYERED|WS_EX_TRANSPARENT,
        cls.lpszClassName,L"",WS_POPUP,0,0,W,H,nullptr,nullptr,instance,nullptr);
    DWORD style=WS_OVERLAPPED|WS_CAPTION|WS_SYSMENU|WS_MINIMIZEBOX;
    RECT rect={0,0,960,620};AdjustWindowRect(&rect,style,FALSE);
    preview=CreateWindowW(cls.lpszClassName,ui(L"PetCursor · 动作预览",L"PetCursor · Preview"),style,CW_USEDEFAULT,CW_USEDEFAULT,
        rect.right-rect.left,rect.bottom-rect.top,nullptr,nullptr,instance,nullptr);
    if(!overlay||!preview)return 1;
    taskbar=RegisterWindowMessageW(L"TaskbarCreated");
    tray.cbSize=sizeof tray;tray.hWnd=overlay;tray.uID=1;tray.uFlags=NIF_ICON|NIF_MESSAGE|NIF_TIP;
    tray.uCallbackMessage=WM_APP+1;tray.hIcon=cls.hIcon;wcscpy(tray.szTip,L"PetCursor");
    if(!Shell_NotifyIconW(NIM_ADD,&tray)||!SetTimer(overlay,1,16,nullptr))return 1;
    gpu.nonblocking=true;
    enable(true);
    HANDLE pulse=CreateWaitableTimerExW(nullptr,nullptr,0x00000002,TIMER_ALL_ACCESS);
    LARGE_INTEGER due;due.QuadPart=-160000;
    if(pulse&&!SetWaitableTimer(pulse,&due,16,nullptr,nullptr,FALSE)){CloseHandle(pulse);pulse=nullptr;}
    if(pulse)SetTimer(overlay,1,100,nullptr);
    MSG msg{};
    while(msg.message!=WM_QUIT){
        DWORD wait=MsgWaitForMultipleObjectsEx(pulse?1:0,&pulse,INFINITE,QS_ALLINPUT,MWMO_INPUTAVAILABLE);
        if(wait==WAIT_FAILED)break;
        if(pulse&&wait==WAIT_OBJECT_0)SendMessageW(overlay,WM_TIMER,1,0);
        for(int i=0;i<32&&PeekMessageW(&msg,nullptr,0,0,PM_REMOVE);i++){
            if(msg.message==WM_QUIT)break;
            TranslateMessage(&msg);DispatchMessageW(&msg);
        }
    }
    if(pulse)CloseHandle(pulse);
    audio::stop();enable(false);Shell_NotifyIconW(NIM_DELETE,&tray);KillTimer(overlay,1);
    DestroyWindow(preview);DestroyWindow(overlay);surface.close();atlas.close();
    for(auto* image:cursorImages)delete image;
    strip.reset();
    GdiplusShutdown(token);
    if(catIcon)DestroyIcon(catIcon);
    if(activeDot)CloseHandle(activeDot);
    if(watcher)CloseHandle(watcher);
    CloseHandle(mutex);return 0;
}
