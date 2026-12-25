#pragma once
#include <stdint.h>

typedef struct { float x,y; } PetPoint;
typedef struct { PetPoint a,b; float radius; int rgb; } PetMark;

static inline PetPoint petOffset(PetPoint p,float x,float y) {
    PetPoint result={p.x+x,p.y+y};
    return result;
}

static inline int petMarks(int k,int dir,int sleep,const uint8_t *data,int len,PetMark *out,int capacity) {
    PetPoint rig[8][32];
    int count[8],n=0;
    const int minimum[]={5,5,5,5,2,3,3,5};
    for(int i=0;i<8;i++){
        if(len<1)return 0;
        count[i]=*data++;len--;
        if(count[i]<minimum[i]||count[i]>32||len<count[i]*4)return 0;
        for(int j=0;j<count[i];j++,data+=4,len-=4){
            rig[i][j].x=(int16_t)(data[0]+256*data[1])/10.f;
            rig[i][j].y=(int16_t)(data[2]+256*data[3])/10.f;
        }
    }
    const int fur[]={0,0,0x292737,0xffedd1,0xefd2ac,0x9495a5,0xe56628,0xfff4ef,0x995437,0xf3c78d,0x282636,0x72bb50};
    const int ink=0x241c28,milk=0xfff9ec,pink=0xf48b94,brown=0x593634;
    if(k<2||k>=12)return 0;
    int base=fur[k],dark=k==4?brown:k==5?0x505165:k==9?0xad582d:k==3?ink:base;
    PetPoint head=rig[7][4],hip=rig[7][0],chest=rig[7][2];
    int side=dir<4&&dir>0?1:dir>4?-1:0,profile=dir==2||dir==6;
    int front=dir<=2||dir>=6;
#define MARK(a,b,r,c) do { if(n>=capacity)return 0; PetMark m={a,b,r,c};out[n++]=m; }while(0)
#define DOT(p,r,c) MARK(p,p,r,c)
#define H(x,y) petOffset(head,x,y)
    if(k==7||k==8)DOT(rig[4][1],7,k==7?milk:base);
    else if(k!=11)for(int i=1;i<count[4];i++){
        int tip=i>=count[4]-3;
        MARK(rig[4][i-1],rig[4][i],k==6?8:4.6f,tip&&(k==6||k==2||k==9)?milk:k==5&&i%4<2?base:dark);
    }
    for(int pass=0;pass<2;pass++){
        for(int j=0;j<4;j++){
            PetPoint *leg=rig[j];
            if((side?leg[1].x<leg[0].x?side==1:side==-1:j%2==0)!=pass)continue;
            int color=pass?base:((base>>1)&0x7f7f7f)+((base>>2)&0x3f3f3f);
            MARK(leg[1],leg[2],6,color);
            MARK(leg[2],leg[3],5,k==6?brown:color);
            MARK(leg[3],leg[4],5,k==4||k==6?brown:k==2||k==3||k==9?milk:color);
        }
        if(!pass){
            MARK(hip,chest,15,base);
            if(k==3||k==9)DOT(hip,11,k==3?0xe47933:dark);
            if(k==5)for(int i=-1;i<=1;i++)MARK(petOffset(hip,i*6,-11),petOffset(hip,i*6,-5),2,dark);
            if(front&&(k==2||k==6))DOT(petOffset(chest,side*4,3),11,milk);
        }
    }
    for(int s=-1;s<=1;s+=2){
        PetPoint root=H(s*12,-11),tip;
        if(k==7){
            tip=H(s*19,-40+(rig[s>0?5:6][2].y-head.y+30)*0.35f);
            MARK(root,tip,6,base);MARK(root,tip,3,pink);
        }else if(k==8||k==11){
            DOT(root,9,base);if(k==8)DOT(root,5,brown);
        }else if(k!=9){
            int ear=k==3&&s>0?0xe47933:dark;
            for(int i=0;i<=7;i++)DOT(H(s*(12+i*.7f),-11-i*2),9.f-i,ear);
            MARK(root,H(s*15,-20),2,pink);
        }
    }
    MARK(H(-4,0),H(4,0),16,base);
    if(k==9)for(int s=-1;s<=1;s+=2)MARK(H(s*15,-10),H(s*21,4),6,dark);
    if(k==3||k==9)DOT(H(-9,-5),10,dark);
    if(k==3)DOT(H(9,-7),8,0xe47933);
    if(k==5)for(int i=-1;i<=1;i++)MARK(H(i*6,-13),H(i*5,-8),1.9f,dark);
    if(k==10){
        MARK(H(-8,-16),H(5,-27),8,0xdd2439);
        MARK(H(5,-28),H(19,-18),5,0xdd2439);
        DOT(H(20,-16),6,milk);MARK(H(-16,-12),H(14,-16),4,milk);
    }
    if(front){
        int dx=side*(profile?14:6);
        if(k==4)DOT(H(dx*.7f,2),13,brown);
        if(k!=11)MARK(H(dx-4,8),H(dx+4,8),7,k==8?0xf1b477:milk);
        for(int s=-1;s<=1;s+=2){
            if(profile&&s==side)continue;
            PetPoint eye=H(dx+s*(profile?3:8),k==11?-11:-2);
            if(sleep)MARK(petOffset(eye,-3,0),petOffset(eye,3,0),1.4f,ink);
            else{
                DOT(eye,5,k==4?0x7adefa:k==2||k==10?0xb4ea83:milk);
                DOT(petOffset(eye,side,0),3.6f,ink);DOT(petOffset(eye,side-1,-1.5f),1.2f,0xffffff);
            }
        }
        if(k!=11)DOT(H(dx,5),k==8||k==9?3.f:2.f,k==2||k==7?pink:ink);
        MARK(H(dx-3,8),H(dx,10),1,ink);MARK(H(dx,10),H(dx+3,8),1,ink);
    }
#undef H
#undef DOT
#undef MARK
    return n;
}
