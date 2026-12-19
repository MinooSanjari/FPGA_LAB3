#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include "platform.h"
#include "xparameters.h"
#include "xil_printf.h"
#include "xil_io.h"
#include "xtmrctr.h"
#include "xaxidma.h"
#include "xintc.h"
#include "xil_exception.h"

#define WIDTH 160
#define HEIGHT 120
#define TOTAL_PIXELS (WIDTH * HEIGHT)

#define TIMER_DEV_ID  XPAR_TMRCTR_0_DEVICE_ID
#define INTC_DEV_ID  XPAR_INTC_0_DEVICE_ID
#define BRAM_BASEADDR 0xC0000000
#define SRC_BUFFER_BASE (BRAM_BASEADDR + 0x00000000)
#define DST_BUFFER_BASE (BRAM_BASEADDR + 0x00008000)
#define DMA_BASE_ADDR 0x41E00000

#define DMA_TX_INTR_ID 1
#define DMA_RX_INTR_ID 2

XTmrCtr TimerInstance;
XAxiDma AxiDma;
XIntc   IntcInstance;

volatile int TxDone = 0;
volatile int RxDone = 0;

void send_image_over_uart() {
    // read pixels from DST_BUFFER_BASE and send over uart with xil_printf
    // format for python script: "START_IMAGE\r\n", then each pixel ("%d\r\n"), then "END_IMAGE\r\n"

}

void TxIntrHandler(void *Callback) {
    // ack TX irq using XAxiDma_IntrAckIrq (XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DMA_TO_DEVICE)
    // set TxDone = 1

}

void RxIntrHandler(void *Callback) {
    // ack RX irq using XAxiDma_IntrAckIrq (XAXIDMA_IRQ_ALL_MASK, XAXIDMA_DEVICE_TO_DMA)
    // set RxDone = 1

}

int init_interrupt_system() {
    // init intc: XIntc_Initialize
    // connect TxIntrHandler & RxIntrHandler to DMA_TX_INTR_ID / DMA_RX_INTR_ID: XIntc_Connect
    // enable both intr IDs (XIntc_Enable) and start in XIN_REAL_MODE (XIntc_Start)
    // setup microblaze exceptions: Xil_ExceptionInit, Xil_ExceptionRegisterHandler (XIL_EXCEPTION_ID_INT, XIntc_InterruptHandler), Xil_ExceptionEnable

    return XST_SUCCESS;
}

int init_dma() {
    // lookup config with XAxiDma_LookupConfigBaseAddr(DMA_BASE_ADDR) and init with XAxiDma_CfgInitialize
    // soft reset dma (XAxiDma_Reset) and wait on XAxiDma_ResetIsDone
    // enable interrupts for both S2MM (XAXIDMA_DEVICE_TO_DMA) and MM2S (XAXIDMA_DMA_TO_DEVICE) using XAxiDma_IntrEnable

    return XST_SUCCESS;
}

int main() {
    u32 t_start = 0, t_end = 0, hw_cycles = 0;
    init_platform();

    // small delay so serial terminal has time to connect
    for (volatile int i = 0; i < 50000000; i++);

    // init timer (XTmrCtr_Initialize), dma, and interrupt system


    // start timer ch0 (XTmrCtr_Start) and read t_start (XTmrCtr_GetValue)
    // reset TxDone / RxDone flags
    // start DMA transfers with XAxiDma_SimpleTransfer (note: arm S2MM first, then MM2S!)
    // wait until both RxDone and TxDone are set
    // read t_end, stop timer (XTmrCtr_Stop), calc hw_cycles


    u8 *dst = (u8 *)DST_BUFFER_BASE;
    int nonzero_count = 0;
    u8 max_val = 0;
    for (int i = 0; i < TOTAL_PIXELS; i++) {
        if (dst[i] > 0) nonzero_count++;
        if (dst[i] > max_val) max_val = dst[i];
    }


    send_image_over_uart();

    cleanup_platform();
    while (1);
    return 0;
}