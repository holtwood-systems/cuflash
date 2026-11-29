#include "cuflash/flash_attention.h"
#include <cuda_fp16.h>
#include <cuda_runtime.h>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <vector>

static void ck(cudaError_t e, const char *what) {
    if (e != cudaSuccess) { std::fprintf(stderr, "%s: %s\n", what, cudaGetErrorString(e)); std::exit(1); }
}
static void ckfa(cuflash::FlashAttentionError e, const char *what) {
    if (e != cuflash::FlashAttentionError::SUCCESS) { std::fprintf(stderr, "%s: flash error %d\n", what, (int)e); std::exit(1); }
}

int main() {
    const int batch=1, heads=8;
    const int seqs[]={512,1023,1024,1025,2048,4096};
    const int dims[]={32,64,128};
    std::printf("seq,head_dim,causal,ms,gflops\n");
    for (int hd: dims) for (int seq: seqs) {
        if (hd != 128 && !(seq==1024 || seq==2048 || seq==4096)) continue;
        const size_t n=(size_t)batch*heads*seq*hd, lsz=(size_t)batch*heads*seq;
        half *q,*k,*v,*o; float *l;
        ck(cudaMalloc(&q,n*2),"mq");ck(cudaMalloc(&k,n*2),"mk");ck(cudaMalloc(&v,n*2),"mv");ck(cudaMalloc(&o,n*2),"mo");ck(cudaMalloc(&l,lsz*4),"ml");
        ck(cudaMemset(q,0,n*2),"zq");ck(cudaMemset(k,0,n*2),"zk");ck(cudaMemset(v,0,n*2),"zv");
        cudaStream_t st; ck(cudaStreamCreate(&st),"stream");
        cudaEvent_t a,b; ck(cudaEventCreate(&a),"ea");ck(cudaEventCreate(&b),"eb");
        const float scale=0.125f;
        for (int causal=0; causal<=1; ++causal) {
            for(int i=0;i<10;i++) ckfa(cuflash::flash_attention_forward(q,k,v,o,l,batch,heads,seq,hd,scale,causal,st),"warm");
            ck(cudaStreamSynchronize(st),"sw");
            int iters = seq>=4096?30:(seq>=2048?60:120);
            ck(cudaEventRecord(a,st),"ra");
            for(int i=0;i<iters;i++) ckfa(cuflash::flash_attention_forward(q,k,v,o,l,batch,heads,seq,hd,scale,causal,st),"run");
            ck(cudaEventRecord(b,st),"rb");ck(cudaEventSynchronize(b),"sb");
            float ms=0;ck(cudaEventElapsedTime(&ms,a,b),"elapsed");ms/=iters;
            double flops=4.0*batch*heads*(double)seq*seq*hd*(causal?0.5:1.0);
            std::printf("%d,%d,%d,%.6f,%.2f\n",seq,hd,causal,ms,flops/ms/1e6);
        }
        cudaEventDestroy(a);cudaEventDestroy(b);cudaStreamDestroy(st);cudaFree(q);cudaFree(k);cudaFree(v);cudaFree(o);cudaFree(l);
    }
}
