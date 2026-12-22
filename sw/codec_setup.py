"""Configure the PYNQ-Z2 ADAU1761 codec for the gatewave bitstream.

Run on the board as root after loading the overlay. Register sequence follows
PYNQ v3.1 config_audio_codec + the mixer/volume writes of play()
(pynq/lib/_pynq/_audio/audio_adau1761.cpp), except: the codec runs straight from
our MCLK (11.2896 MHz = 256 * 44.1 kHz) instead of its PLL from 10 MHz, and the
headphone volume starts low.
"""

import fcntl
import os

I2C_DEV = "/dev/i2c-1"  # PS I2C1 over EMIO
I2C_SLAVE = 0x0703  # linux/i2c-dev.h
CODEC_ADDR = 0x3B  # ADDR1 = ADDR0 = 1, driven by o_codec_addr
HP_VOLUME = 40  # 0 = -57 dB, 57 = 0 dB, 63 = +6 dB


def hp_volume(volume: int) -> int:
    # volume[7:2], unmute bit 1, enable bit 0
    return (volume << 2) | 0x3


# (register address low byte, value); the high byte is always 0x40
REGS = [
    (0x00, 0x01),  # R0 clock: MCLK direct, INFREQ 256*fs, core on (TODO datasheet)
    (0x0A, 0x00),  # R4 record mixer left off
    (0x0C, 0x00),  # R6 record mixer right off
    (0x0E, 0xB3),  # R8 left diff input volume
    (0x0F, 0xB3),  # R9 right diff input volume
    (0x10, 0x01),  # R10 mic bias
    (0x14, 0x20),  # R14 ALC 3
    (0x15, 0x00),  # R15 serial port: slave
    (0x19, 0x33),  # R19 ADC control
    (0x1C, 0x21),  # R22 playback mixer left: left DAC in, mixer on
    (0x1E, 0x41),  # R24 playback mixer right: right DAC in, mixer on
    (0x1D, 0x00),  # R23 playback mixer left 1
    (0x1F, 0x00),  # R25 playback mixer right 1
    (0x23, hp_volume(HP_VOLUME)),  # R29 headphone left
    (0x24, hp_volume(HP_VOLUME)),  # R30 headphone right
    (0x29, 0x03),  # R35 playback power management
    (0x2A, 0x03),  # R36 DAC control: both DACs on
    (0xF2, 0x01),  # R58 serial input route
    (0xF3, 0x01),  # R59 serial output route
    (0xF5, 0x01),  # R61 DSP enable
    (0xF6, 0x01),  # R62 DSP run
    (0xF9, 0x7F),  # R65 clock enable 0
    (0xFA, 0x03),  # R66 clock enable 1
]


def main() -> None:
    fd = os.open(I2C_DEV, os.O_RDWR)
    try:
        fcntl.ioctl(fd, I2C_SLAVE, CODEC_ADDR)
        for reg, val in REGS:
            os.write(fd, bytes([0x40, reg, val]))
        for reg, val in REGS:
            os.write(fd, bytes([0x40, reg]))
            got = os.read(fd, 1)[0]
            if got != val:
                print(f"0x40{reg:02X}: wrote 0x{val:02X}, read 0x{got:02X}")
    finally:
        os.close(fd)
    print("codec configured")


if __name__ == "__main__":
    main()
