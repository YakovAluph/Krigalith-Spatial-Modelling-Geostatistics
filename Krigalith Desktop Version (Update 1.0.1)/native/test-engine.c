#include "gpu-engine.h"
#include <assert.h>
#include <math.h>
int main(void) {
    Engine a[4];
    size_t n = 0;
    assert(busiest(a,n)==-1);
    assert(!add_engine(a,&n,4,L"_Total",92));
    assert(add_engine(a,&n,4,L"pid_8_luid_0x0_0xAB_phys_0_eng_1_engtype_3D",0));
    assert(busiest(a,n)==0);
    assert(add_engine(a,&n,4,L"pid_19_luid_0x0_0xAB_phys_0_eng_1_engtype_3D",27.6));
    assert(add_engine(a,&n,4,L"pid_32_luid_0x0_0xAB_phys_0_eng_1_engtype_3D",40));
    assert(add_engine(a,&n,4,L"pid_18_luid_0x0_0xAB_phys_0_eng_2_engtype_Copy",43));
    assert(add_engine(a,&n,4,L"pid_12_luid_0x0_0xCD_phys_0_eng_1_engtype_3D",59));
    assert(n==3 && busiest(a,n)==68);
    assert(!add_engine(a,&n,4,L"pid_2_luid_0x0_0xCD_phys_0_eng_1_engtype_3D",NAN));
    assert(add_engine(a,&n,4,L"pid_42_luid_0x0_0xAB_phys_0_eng_1_engtype_3D",35));
    assert(busiest(a,n)==100);
}
