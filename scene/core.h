// Small freestanding C++ runtime. The camera and the track share metre units.
using simd_float3 = float __attribute__((ext_vector_type(3)));
using simd_float4 = float __attribute__((ext_vector_type(4)));
namespace std {
template<class T> struct initializer_list {
  const T *a;
  __SIZE_TYPE__ n;
  const T* begin()const{return a;}
  const T* end()const{return a+n;}
};
template<class A, class B> struct pair {A first;B second;};
template<class T> T min(T a,T b){return a<b?a:b;}
template<class T> T max(T a,T b){return a>b?a:b;}
template<class T> T clamp(T x,T a,T b){return min(max(x,a),b);}
}
using namespace std;
extern "C" {
float sinf(float),cosf(float),tanf(float),asinf(float),powf(float,float),expf(float),fmodf(float,float);
void upload(unsigned,void*,unsigned,void*,unsigned);
void *memset(void* dst,int v,unsigned n){
  auto p=static_cast<unsigned char*>(dst);
  for(unsigned i=0;i<n;i++)p[i]=v;
  return dst;
}
void *memcpy(void* dst,const void* src,unsigned n){
  auto p=static_cast<unsigned char*>(dst);
  auto q=static_cast<const unsigned char*>(src);
  for(unsigned i=0;i<n;i++)p[i]=q[i];
  return dst;
}
}
inline float sin(float x){return sinf(x);}
inline float sqrtf(float a){return __builtin_sqrtf(a);}
inline float floorf(float a){return __builtin_floorf(a);}
inline float fabsf(float a){return __builtin_fabsf(a);}
inline float abs(float a){return __builtin_fabsf(a);}
inline float copysignf(float a,float b){return __builtin_copysignf(a,b);}
float simd_reduce_min(simd_float3 a){return min(a.x,min(a.y,a.z));}
float simd_dot(simd_float3 a,simd_float3 b){auto v=a*b;return v.x+v.y+v.z;}
simd_float3 simd_cross(simd_float3 a,simd_float3 b){return a.yzx*b.zxy-a.zxy*b.yzx;}
float simd_length(simd_float3 a){return sqrtf(simd_dot(a,a));}
simd_float3 simd_normalize(simd_float3 a){return a/max(1e-15f,simd_length(a));}
