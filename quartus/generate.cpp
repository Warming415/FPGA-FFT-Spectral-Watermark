// Run in project directory: g++ -std=c++17 -O2 generate.cpp -o generate
#include <cmath>
#include <complex>
#include <fstream>
#include <iomanip>
#include <random>
#include <iostream>
#include <algorithm>
using namespace std;
using C=complex<double>;
constexpr int N=64;
const double tau=2*acos(-1.);
C image[N][N], temp[N][N], spectrum[N][N];
int maskv[N][N], marked[N][N];
void transform(C src[][N],C dst[][N],int sign){
 for(int y=0;y<N;y++)for(int k=0;k<N;k++){
  C sum{};for(int x=0;x<N;x++)sum+=src[y][x]*polar(1.,sign*tau*k*x/N);
  temp[y][k]=sum;
 }
 for(int k=0;k<N;k++)for(int x=0;x<N;x++){
  C sum{};for(int y=0;y<N;y++)sum+=temp[y][x]*polar(1.,sign*tau*k*y/N);
  dst[k][x]=sign==1?sum/4096.:sum;
 }
}
int main(){
 ifstream in("mask.txt");ofstream pixels("pixels.hex"),tw("twiddle.hex");
 for(int y=0;y<N;y++)for(int x=0;x<N;x++){
  if(!(in>>maskv[y][x]))return 1;
  image[y][x]=30-maskv[y][x];
 }
 transform(image,spectrum,-1);
 const int font[10][5]={{7,5,5,5,7},{2,6,2,2,7},{7,1,7,4,7},{7,1,7,1,7},{5,5,7,1,1},{7,4,7,1,7},{7,4,7,5,7},{7,1,2,2,2},{7,5,7,5,7},{7,5,7,1,7}};
 const char* id="24041827";mt19937 rng(24041827);
 bool bits[5][32]={};
 for(int iteration=0;iteration<48;iteration++){
 rng.seed(24041827);
 for(int r=0;r<5;r++)for(int col=0;col<32;col++){
  bool on=col%4<3 && ((font[id[col/4]-'0'][r]>>(2-min(col%4,2)))&1);
  bits[r][col]=on;
  int y=(8+r+32)%64,x=(16+col+32)%64;
  C v=polar(on?220.:0.,tau*rng()/4294967296.);
  spectrum[y][x]=v;spectrum[(64-y)%64][(64-x)%64]=conj(v);
 }
 transform(spectrum,image,1);
 if(iteration<47){
   for(int y=0;y<N;y++)for(int x=0;x<N;x++){
     double base=30-maskv[y][x];
     image[y][x]=clamp(image[y][x].real(),base-1,base+1);
   }
   transform(image,spectrum,-1);
 }
 }

 for(int y=0;y<N;y++)for(int x=0;x<N;x++){
  int m=maskv[y][x], b=30-m;
  marked[y][x]=clamp(int(lround(image[y][x].real())),b-1,b+1);
  int rgb=((29-25*m/255)<<11)|((59-37*m/255)<<5)|b;
  pixels<<hex<<setw(6)<<setfill('0')<<((rgb<<5)|marked[y][x])<<'\n';
  image[y][x]=marked[y][x];
 }
 transform(image,spectrum,-1);int errors=0;
 for(int r=0;r<5;r++)for(int c=0;c<32;c++)
 errors+=(abs(spectrum[40+r][(48+c)%64])>100)!=bits[r][c];
 cout<<"Recovered glyph pixel errors: "<<errors<<"/160\n";
 for(int k=0;k<32;k++)tw<<hex<<setw(4)<<setfill('0')<<(int(lround(4096*cos(tau*k/64)))&65535)<<setw(4)<<(int(lround(-4096*sin(tau*k/64)))&65535)<<'\n';
 return errors!=0;
}
