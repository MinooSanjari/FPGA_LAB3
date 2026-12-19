from PIL import Image

WIDTH = 160
HEIGHT = 120

img = Image.open('input.png').convert('L')
img = img.resize((WIDTH, HEIGHT))
pixels = list(img.getdata())

with open('image_32bit.coe', 'w') as f:
    f.write("memory_initialization_radix=16;\n")
    f.write("memory_initialization_vector=\n")

    for i in range(0, len(pixels), 4):
        p0 = pixels[i]     
        p1 = pixels[i+1]   
        p2 = pixels[i+2]   
        p3 = pixels[i+3]   

        word_32bit = (p3 << 24) | (p2 << 16) | (p1 << 8) | p0

        if i == len(pixels) - 4:
            f.write(f"{word_32bit:08X};\n")
        else:
            f.write(f"{word_32bit:08X},\n")

print("32-bit COE generated successfully!")

with open('sobel RTL/test_image_160x120.hex', 'w') as f:
    for p in pixels:
        f.write(f"{p:02X}\n")

print("8-bit HEX for $readmemh generated successfully!")