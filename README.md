# FFTunneler: Music-Reactive FPGA Visualizer

A real-time, audio-reactive visualizer that runs entirely in hardware. Audio from a DJ controller is digitized, analyzed with a 1024-point FFT, split into bass, mid, and treble bands, and used to drive animated graphics streamed out over HDMI.

Final project for **MIT 6.205 (Digital Systems Laboratory I), Fall 2026**, by Kyran and Michael Wang.

## Overview

```
Pioneer DDJ-FLX4 --> Pmod I2S2 --> audio pipeline (FFT) --> feature extraction --> video pipeline --> HDMI
   (audio out)        (ADC)         clk: audio domain       bass / mid / treble    74.25 MHz pixel clk
```

The design targets a **Real Digital Urbana board (Xilinx Spartan-7)**. Audio comes in through a Digilent **Pmod I2S2** on Pmod A (ADC in master mode), and video goes out over the board's HDMI port at 74.25 MHz pixel clock.

## Features

- Live audio capture over I2S from a DJ controller or laptop audio jack
- 1024-point FFT with windowing and magnitude computation
- Spectrum bar graph rendered on screen from real audio
- Multi-band peak extraction producing 8-bit bass, mid, and treble features
- Clock domain crossing between the audio and pixel domains
- Procedural graphics driven by the audio features: a reactive circle (baseline goal) and a geometric tunnel (main goal)

## Architecture

### Audio pipeline

| Module | Role |
| --- | --- |
| `i2s_rx` | Receives I2S audio samples from the Pmod I2S2 ADC |
| `sample_buffer` | Buffers samples for the FFT frame |
| `window_apply` | Applies a window function to each frame |
| `fft_processor` | 1024-point FFT |
| `fft_magnitude_squared` | Converts FFT output to magnitude squared |
| `spectrum_bars` | Reduces the spectrum to bar indices and heights |
| `multi_band_peak_extractor` | Extracts bass / mid / treble peaks |
| `audio_features_cdc` | Moves the 8-bit band features into the pixel clock domain |

### Video pipeline

| Module | Role |
| --- | --- |
| HDMI output | 74.25 MHz pixel-clock video timing and TMDS output |
| `feature_smoothing` | Smooths the band features so the visuals do not flicker |
| `transient_detector` | Detects beats and sudden energy changes |
| `animation_ctrl` | Turns features and transients into animation state |
| `tunnel_renderer` | Procedurally renders the animated tunnel |

The bar graph interface between the two halves is `bar_index[5:0]`, `bar_height[7:0]`, and `bar_valid`, all in the 74.25 MHz pixel domain.

> Module names above are from the project plan. Check the source tree for the exact file layout.

## Hardware

- Real Digital Urbana board (Spartan-7)
- Digilent Pmod I2S2 (audio ADC/DAC), plugged into Pmod A
- HDMI monitor and cable
- Audio source: Pioneer DDJ-FLX4 (or any line-level source such as a laptop headphone jack)

## Building

1. Open the project in Vivado (or run the course build scripts) targeting the Urbana board.
2. Generate the bitstream.
3. Program the board and connect HDMI and the audio source.

## Testing

Testbenches are written in Python with [cocotb](https://www.cocotb.org/), run through the cocotb runner with Icarus Verilog.

## Project goals

- **Commitment:** a circular waveform that reacts to basic audio amplitude
- **Main goal:** separate bass, mid, and treble bands and use them to drive the procedural tunnel
- **Stretch:** BPM input over UART, and special effects on buildups and drops

## Team

- **Michael Wang** - audio pipeline (I2S capture, FFT, spectrum analysis)
- **Kyran** - video pipeline (HDMI bring-up, smoothing, transient detection, animation control, tunnel renderer)

## Acknowledgements

Built for MIT 6.205 using course-provided infrastructure and starter code. Thanks to the 6.205 staff for feedback on scoping the graphics.
