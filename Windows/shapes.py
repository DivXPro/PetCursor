import pathlib,struct,math
base=pathlib.Path(__file__).parent
data=(base/'contours.bin').read_bytes()
shapes={32512:[(-.01,.01,0)]}
while data:
    id,n=struct.unpack_from('<II',data)
    shapes[id]=list(struct.iter_unpack('<fff',data[8:8+12*n]))
    data=data[8+12*n:]
def arrow(x,y):
    return abs(x)<=11 and abs(y)<=max(1.1,4.6-abs(abs(x)-6.5)) and (abs(x)<6.5 or abs(y)<=11-abs(x))
def symbol(id,x,y):
    if id in (32642,32643):return arrow((x+y)/2**.5,(x-y)/2**.5) if id==32642 else arrow((x-y)/2**.5,(x+y)/2**.5)
    if id==32646:return arrow(x,y) or arrow(y,x)
    if id==32516:return arrow(y,x) and y<0 or abs(x)<1 and 0<=y<=10
    if id==32651:return (abs(x)<1 and -9<y<4) or (abs(x)<1.6 and 6<y<9) or (3<math.hypot(x,y+6)<5 and y<-5)
    if id==32650:return x*x+y*y<19 or 5<math.hypot(x-8,y+7)<7
    return (abs(y)<9 and abs(x)<abs(y)*.86+1 and abs(y)>5) or abs(abs(x)-abs(y)*.8)<1.1 and abs(y)<8
for id in (32642,32643,32646,32516,32651,32650,32514):
    rows=[]
    for j in range(-32,33):
        start=None
        for i in range(-32,34):
            if symbol(id,i/2,j/2):
                if start is None:start=i
            elif start is not None:
                rows.append((start/2-.01,(i-1)/2+.01,j/2))
                start=None
    shapes[id]=rows
with (base/'shapes.inc').open('w') as f:
    for id,spans in shapes.items():
        f.write('{%d,{'%id+','.join('{%.4ff,%.4ff,%.4ff}'%s for s in spans)+'}},\n')
