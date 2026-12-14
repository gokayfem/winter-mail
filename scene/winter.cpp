#include "core.h"
#include "construction.h"
#include "alps.h"
#include "direction.h"

Uniform view;
extern "C" {
unsigned char* build(){
    locomotive();
    cars();
    line();
    valley();
    return forestOcclusion;
}
Uniform* camera(int w,int h,int f,int sample,int count){
    view=block(w,h,f,sample,count);
    auto next=block(w,h,f,sample+1,count);
    view.nextCam=next.eye;
    view.nextRx=next.rx;
    view.nextUy=next.uy;
    view.nextFw=next.fw;
    view.nextFw.w=next.image.z-view.image.z;
    for(int i=0;i<40;i++)view.nextPoses[i]=next.poses[i];
    return &view;
}
}
