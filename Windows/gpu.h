#pragma once
#include <d3d11.h>
#include <d3dcompiler.h>
#include <wrl/client.h>
#include <vector>
#include <memory>
using Microsoft::WRL::ComPtr;

struct Vec { float x,y,z,w; };
struct Bone { Vec a,b,shadow,up,info; };
struct Uniform { Vec view,head,forward,left,up,colors[8],p1,p2,p3; };
static_assert(sizeof(Uniform)==256&&sizeof(Bone)==80);

struct PoseKey {
    Uniform u;
    std::vector<Bone> bones;
};

struct Atlas {
    Clip clips[16];
    std::vector<PoseKey> tracks[11][16],leftTracks[11][16];
    std::unique_ptr<Bitmap> frog;
    ComPtr<IStream> stream;
    bool open(const wchar_t* path){
        std::unique_ptr<FILE,decltype(&fclose)> file(_wfopen(path,L"rb"),fclose);
        if(!file)return false;
        auto read=[&](void* dst,size_t size){return fread(dst,1,size,file.get())==size;};
        char magic[4];
        if(!read(magic,4)||memcmp(magic,"RIG1",4)||!read(clips,sizeof clips))return false;
        for(int side=0;side<2;side++)for(auto& pet:(side?leftTracks:tracks))for(int j=0;j<16;j++){
            if(side&&j!=0&&j!=3&&j!=4&&j!=5&&j!=6&&j!=11)continue;
            auto c=clips[j];
            if(!c.count||c.count>64||!(c.duration>0&&c.duration<10))return false;
            pet[j].resize(c.count+1);
            for(auto& key:pet[j]){
                if(!read(&key.u,sizeof key.u))return false;
                float n=key.u.view.z;
                if(!(n>=1&&n<=100)||n!=floorf(n))return false;
                key.bones.resize(int(n));
                if(!read(key.bones.data(),key.bones.size()*sizeof(Bone)))return false;
            }
        }
        unsigned size;
        if(!read(&size,4)||!size||size>1048576)return false;
        std::vector<BYTE> bytes(size);
        if(!read(bytes.data(),size)||FAILED(CreateStreamOnHGlobal(nullptr,TRUE,&stream)))return false;
        LARGE_INTEGER zero={};
        if(FAILED(stream->Write(bytes.data(),size,nullptr))||FAILED(stream->Seek(zero,STREAM_SEEK_SET,nullptr)))return false;
        frog.reset(Bitmap::FromStream(stream.Get()));
        return frog&&frog->GetLastStatus()==Ok;
    }
    void close(){frog.reset();stream.Reset();}
} atlas;

struct Projection {
    float c,s;
    explicit Projection(float angle):c(cosf(angle)),s(sinf(angle)){}
    Vec turn(Vec p,bool position,float* shadow=nullptr)const{
        constexpr float a=.42f,b=.9075f;
        float x=p.x-(position?120:0),y=p.y-(position?58:0);
        float ground=(a*y-b*p.z)/(a*a+b*b),height=(b*y+a*p.z)/(a*a+b*b);
        float u=c*x-s*ground,v=s*x+c*ground;
        if(shadow){shadow[0]=u+height*.24f+120;shadow[1]=(v-height*.02f)*a+57;}
        return {u+(position?120:0),a*v+b*height+(position?58:0),-b*v+a*height,p.w};
    }
};

// Offset of the projected paw within the rendered image, in rig units.
struct PawContact {
    float x=0,y=0,weight=0;
    static PawContact from(const Bone* bones,size_t count,int clip,float seconds){
        if(clip<8||clip>10)return {};
        auto smooth=[](float t){t=std::clamp(t,0.f,1.f);return t*t*(3-2*t);};
        float weight=smooth((seconds-.05f)/.05f)*(1-smooth((seconds-.25f)/.05f));
        if(weight==0)return {};
        // The first two paw capsules in the exported rig are left and right.
        PointF paws[2];
        int n=0;
        for(size_t i=0;i<count&&n<2;i++){
            auto& b=bones[i];
            if(b.info.x==7)paws[n++]=PointF((b.a.x+b.b.x)*.5f,220-(b.a.y+b.b.y)*.5f);
        }
        if(n<2)return {};
        auto a=paws[clip==9?1:0],b=paws[clip==8?0:1];
        return {(a.X+b.X)*.5f,(a.Y+b.Y)*.5f,weight};
    }
};

struct GPU {
    ComPtr<ID3D11Device> device;
    ComPtr<ID3D11DeviceContext> ctx;
    ComPtr<ID3D11VertexShader> vs;
    ComPtr<ID3D11PixelShader> ps;
    ComPtr<ID3D11Buffer> constants,primitives;
    bool software=false;
    bool nonblocking=false;
    unsigned completed=0;
    ComPtr<ID3D11RasterizerState> scissor;
    struct Target {
        ComPtr<ID3D11Texture2D> color,readback;
        ComPtr<ID3D11RenderTargetView> view;
        int w=0,h=0;
        int pending=-1,visible=-1;
        PawContact pendingPaw,visiblePaw;
        std::vector<BYTE> pixels;
    } targets[3];
    bool init(){
        auto start=[&](D3D_DRIVER_TYPE type){
            return SUCCEEDED(D3D11CreateDevice(nullptr,type,nullptr,D3D11_CREATE_DEVICE_BGRA_SUPPORT,
                nullptr,0,D3D11_SDK_VERSION,&device,nullptr,&ctx));
        };
        software=!start(D3D_DRIVER_TYPE_HARDWARE);
        if(software&&!start(D3D_DRIVER_TYPE_WARP))return false;
        ComPtr<IDXGIDevice> dxgi;
        ComPtr<IDXGIAdapter> adapter;
        DXGI_ADAPTER_DESC info={};
        if(SUCCEEDED(device.As(&dxgi))&&SUCCEEDED(dxgi->GetAdapter(&adapter))&&SUCCEEDED(adapter->GetDesc(&info))){
            software=software||(info.VendorId==0x1414&&info.DeviceId==0x8c);
            fprintf(stderr,"D3D adapter %ls (%04x:%04x)\n",info.Description,info.VendorId,info.DeviceId);
        }
        D3D11_RASTERIZER_DESC raster={};
        raster.FillMode=D3D11_FILL_SOLID;raster.CullMode=D3D11_CULL_NONE;
        raster.ScissorEnable=TRUE;raster.DepthClipEnable=TRUE;
        if(FAILED(device->CreateRasterizerState(&raster,&scissor)))return false;
        ctx->RSSetState(scissor.Get());
        static const char shader[]=
#include "shader.inc"
        ;
        auto compile=[&](const char* entry,const char* profile,ID3DBlob** result){
            ComPtr<ID3DBlob> errors;
            HRESULT hr=D3DCompile(shader,sizeof(shader)-1,nullptr,nullptr,nullptr,entry,profile,
                                  D3DCOMPILE_OPTIMIZATION_LEVEL3,0,result,&errors);
            if(FAILED(hr)&&errors)fprintf(stderr,"%s\n",(char*)errors->GetBufferPointer());
            return SUCCEEDED(hr);
        };
        ComPtr<ID3DBlob> v,p;
        if(!compile("vs","vs_4_0",&v)||!compile(software?"basic":"fs","ps_4_0",&p))return false;
        if(FAILED(device->CreateVertexShader(v->GetBufferPointer(),v->GetBufferSize(),nullptr,&vs))||
           FAILED(device->CreatePixelShader(p->GetBufferPointer(),p->GetBufferSize(),nullptr,&ps)))return false;
        D3D11_BUFFER_DESC desc={};
        desc.BindFlags=D3D11_BIND_CONSTANT_BUFFER;
        desc.ByteWidth=sizeof(Uniform);
        if(FAILED(device->CreateBuffer(&desc,nullptr,&constants)))return false;
        desc.ByteWidth=sizeof(Bone)*100;
        if(FAILED(device->CreateBuffer(&desc,nullptr,&primitives)))return false;
        ID3D11Buffer* buffers[]={constants.Get(),primitives.Get()};
        ctx->PSSetConstantBuffers(0,2,buffers);
        ctx->VSSetShader(vs.Get(),nullptr,0);
        ctx->PSSetShader(ps.Get(),nullptr,0);
        ctx->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
        return true;
    }
    bool prepare(Target& t,int w,int h){
        if(t.w==w&&t.h==h)return true;
        t=Target{};
        D3D11_TEXTURE2D_DESC d={};
        d.Width=w;d.Height=h;d.MipLevels=d.ArraySize=d.SampleDesc.Count=1;
        d.Format=DXGI_FORMAT_B8G8R8A8_UNORM;
        d.BindFlags=D3D11_BIND_RENDER_TARGET;
        if(FAILED(device->CreateTexture2D(&d,nullptr,&t.color))||
           FAILED(device->CreateRenderTargetView(t.color.Get(),nullptr,&t.view)))return false;
        d.BindFlags=0;d.Usage=D3D11_USAGE_STAGING;d.CPUAccessFlags=D3D11_CPU_ACCESS_READ;
        if(FAILED(device->CreateTexture2D(&d,nullptr,&t.readback)))return false;
        t.w=w;t.h=h;
        return true;
    }
    bool render(Graphics& g,int pet,int clip,float angle,float phase,int x,int y,int w,int h,const POINT* target){
        auto& other=atlas.leftTracks[pet][clip];
        auto& track=cosf(angle)<0&&!other.empty()?other:atlas.tracks[pet][clip];
        float sample=std::clamp(phase,0.f,1.f)*atlas.clips[clip].count;
        size_t index=std::min(size_t(sample),track.size()-2);
        auto& a=track[index];auto& b=track[index+1];
        float f=a.bones.size()==b.bones.size()?sample-index:0;
        auto mix=[f](Vec l,Vec r){return Vec{l.x+(r.x-l.x)*f,l.y+(r.y-l.y)*f,l.z+(r.z-l.z)*f,l.w+(r.w-l.w)*f};};
        Projection project(angle);
        auto u=a.u;
        u.head=project.turn(mix(a.u.head,b.u.head),true);
        u.forward=project.turn(mix(a.u.forward,b.u.forward),false);
        u.left=project.turn(mix(a.u.left,b.u.left),false);
        u.up=project.turn(mix(a.u.up,b.u.up),false);
        u.p1.w=mix(a.u.p1,b.u.p1).w;u.p2=mix(a.u.p2,b.u.p2);
        u.view.w=mix(a.u.view,b.u.view).w;
        float left=240,right=0,top=0,bottom=220;
        auto include=[&](float x,float y,float radius){
            left=std::min(left,x-radius);right=std::max(right,x+radius);
            top=std::max(top,y+radius);bottom=std::min(bottom,y-radius);
        };
        Bone bones[100]={};
        for(size_t i=0;i<a.bones.size();i++){
            auto& l=a.bones[i];auto& r=f?b.bones[i]:l;auto& o=bones[i];
            float sh[4];
            o.a=project.turn(mix(l.a,r.a),true,sh);
            o.b=project.turn(mix(l.b,r.b),true,sh+2);
            o.shadow={sh[0],sh[1],sh[2],sh[3]};
            include(o.a.x,o.a.y,o.a.w+12);include(o.b.x,o.b.y,o.b.w+12);
            include(sh[0],sh[1],o.a.w+12);include(sh[2],sh[3],o.b.w+12);
            o.up=project.turn(mix(l.up,r.up),false);o.info=l.info;
        }
        int kind=w==192?0:w>192?1:2;
        int width=kind==0?(software?120:168):kind==1?(software?192:420):96;
        int height=width*11/12;
        auto& t=targets[kind];
        if(!prepare(t,width,height))return false;
        float scale=w/288.f;
        auto paw=PawContact::from(bones,a.bones.size(),clip,phase*atlas.clips[clip].duration);
        auto composite=[&](BYTE* bytes,int stride,PawContact contact){
            Bitmap image(width,height,stride,PixelFormat32bppPARGB,bytes);
            float ox=x+w*.5f-120*scale,oy=y+h*128.f/168-162*scale;
            if(target){
                ox+=(target->x-contact.x*scale-ox)*contact.weight;
                oy+=(target->y-contact.y*scale-oy)*contact.weight;
            }
            g.DrawImage(&image,ox,oy,240*scale,220*scale);
        };
        bool async=nonblocking&&kind==0;
        if(async&&t.pending>=0){
            D3D11_MAPPED_SUBRESOURCE map;
            HRESULT hr=ctx->Map(t.readback.Get(),0,D3D11_MAP_READ,D3D11_MAP_FLAG_DO_NOT_WAIT,&map);
            if(hr==DXGI_ERROR_WAS_STILL_DRAWING){
                if(t.visible==pet)composite(t.pixels.data(),width*4,t.visiblePaw);
                return true;
            }
            if(FAILED(hr))return false;
            t.pixels.resize(width*height*4);
            for(int row=0;row<height;row++)memcpy(t.pixels.data()+row*width*4,(BYTE*)map.pData+row*map.RowPitch,width*4);
            ctx->Unmap(t.readback.Get(),0);
            t.visiblePaw=t.pendingPaw;
            t.visible=t.pending;t.pending=-1;completed++;
        }
        u.view.x=width/240.f;u.view.y=float(height);
        ctx->UpdateSubresource(constants.Get(),0,nullptr,&u,0,0);
        ctx->UpdateSubresource(primitives.Get(),0,nullptr,bones,0,0);
        auto view=t.view.Get();ctx->OMSetRenderTargets(1,&view,nullptr);
        D3D11_VIEWPORT vp={0,0,float(width),float(height),0,1};
        ctx->RSSetViewports(1,&vp);
        D3D11_RECT bounds={LONG(floorf(left*u.view.x)),LONG(floorf(height-top*u.view.x)),
                           LONG(ceilf(right*u.view.x)),LONG(ceilf(height-bottom*u.view.x))};
        ctx->RSSetScissorRects(1,&bounds);
        const float clear[4]={};
        ctx->ClearRenderTargetView(view,clear);
        ctx->Draw(3,0);
        ctx->CopyResource(t.readback.Get(),t.color.Get());
        if(async){
            ctx->Flush();
            t.pendingPaw=paw;
            t.pending=pet;
            if(t.visible==pet)composite(t.pixels.data(),width*4,t.visiblePaw);
            return true;
        }
        D3D11_MAPPED_SUBRESOURCE map;
        if(FAILED(ctx->Map(t.readback.Get(),0,D3D11_MAP_READ,0,&map)))return false;
        composite((BYTE*)map.pData,map.RowPitch,paw);
        ctx->Unmap(t.readback.Get(),0);
        return true;
    }
} gpu;
