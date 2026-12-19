import cv2
import numpy as np
import serial
import serial.tools.list_ports

COM_PORT = 'COM10'  
BAUD_RATE = 115200  
WIDTH = 160
HEIGHT = 120
TOTAL_PIXELS = WIDTH * HEIGHT


def list_available_ports():
    ports = serial.tools.list_ports.comports()
    print("Available COM ports:")
    for p in ports:
        print(f"  {p.device} - {p.description}")


def main():
    try:
        ser = serial.Serial(COM_PORT, BAUD_RATE, timeout=5)
    except serial.SerialException as e:
        print(f"Could not open {COM_PORT}: {e}")
        list_available_ports()
        return

    ser.reset_input_buffer()
    print('Ready. Listening to FPGA...')

    garbage_count = 0

    while True:
        raw = ser.readline()
        line = raw.decode('utf-8', errors='ignore').strip()

        if 'START_IMAGE' in line:
            print('START_IMAGE received! Receiving pixels...', flush=True)
            break

        if line:
            garbage_count += 1
            if garbage_count <= 10:
                print(f"Unexpected line (raw bytes: {raw!r})")
            if garbage_count > 500:
                print("Too many unreadable lines — check baud rate and "
                      "the axi_uartlite_0 IP configuration in Vivado.")
                ser.close()
                return

    pixels = []
    while len(pixels) < TOTAL_PIXELS:
        line = ser.readline().decode('utf-8', errors='ignore').strip()
        if line == 'END_IMAGE':
            break
        if line.isdigit():
            pixels.append(int(line))
            if len(pixels) % 2000 == 0:
                percent = (len(pixels) * 100) // TOTAL_PIXELS
                print(
                    f'Receiving... {len(pixels)} / {TOTAL_PIXELS} ({percent}%)',
                    flush=True,
                )

    ser.close()

    if len(pixels) == TOTAL_PIXELS:
        img = np.array(pixels, dtype=np.uint8).reshape((HEIGHT, WIDTH))
        output_path = r'C:\Users\RP\Desktop\FPGA_lab\PlanB\Vivado\Ca3_Sobel\sobel_output.png'
        cv2.imwrite(output_path, img)
        print(f"Image saved as '{output_path}'!")
        cv2.imshow('Sobel Filter Output', img)
        cv2.waitKey(0)
        cv2.destroyAllWindows()
    else:
        print(f'Received {len(pixels)} / {TOTAL_PIXELS} pixels.')


if __name__ == '__main__':
    main()