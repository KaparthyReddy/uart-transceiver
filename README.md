# uart-transceiver

A parameterized 8-N-1 UART transmitter and receiver in Verilog. Includes a full loopback testbench that sends `"HELLO\n"` and verifies every received byte. Simulated using Icarus Verilog, fully containerized with Docker.

---

## What is UART?

UART (Universal Asynchronous Receiver-Transmitter) is a serial communication protocol. It sends data one bit at a time over a single wire with no shared clock — both ends just agree on a baud rate. The **8-N-1** format used here means:

```
[START bit] [D0 D1 D2 D3 D4 D5 D6 D7] [STOP bit]
  (low)         8 data bits, LSB first     (high)
```

---

## Features

- **Parameterized** — set any `CLK_FREQ` and `BAUD_RATE` at instantiation
- **TX** — baud-rate clock divider, shifts bits out LSB-first through START → DATA → STOP states
- **RX** — 2-FF metastability synchroniser, centre-of-bit sampling for noise immunity, framing error detection
- **Loopback testbench** — TX wire directly connected to RX input; transmits and verifies `"HELLO\n"` byte by byte
- **VCD waveform output** — open `uart_wave.vcd` in GTKWave to inspect the raw serial bitstream

---

## Project Structure

```
uart-transceiver/
├── uart_tx.v    # Transmitter — START/DATA/STOP state machine
├── uart_rx.v    # Receiver   — synchroniser + centre-sampling FSM
├── uart_tb.v    # Loopback testbench
├── Dockerfile   # Ubuntu 22.04 + Icarus Verilog
└── run.sh       # Compile + simulate script
```

---

## How It Works

### TX State Machine

```
IDLE ──(tx_valid)──► START ──(1 bit period)──► DATA ──(8 bits)──► STOP ──► IDLE
                       low                    LSB first             high
```

`tx_ready` is high only in IDLE, signalling the transmitter is free for the next byte.

### RX State Machine

```
IDLE ──(rx falls low)──► START ──(wait ½ bit)──► DATA ──(8 bits, centre-sampled)──► STOP ──► IDLE
                          verify still low         shift into rx_shift               check high
```

Sampling at the **centre** of each bit period gives maximum margin against noise and baud-rate mismatch. A framing error is flagged if the stop bit is not high.

---

## Simulation Output

```
  UART Transceiver — Loopback Test
  CLK=1000000 Hz  BAUD=100000  clks/bit=10
  Sending: H E L L O \n
  ─────────────────────────────────────
  [TX] sending 0x48
  [RX] byte 0: 0x48 ('H')  ✓
  [TX] sending 0x45
  [RX] byte 1: 0x45 ('E')  ✓
  [TX] sending 0x4c
  [RX] byte 2: 0x4c ('L')  ✓
  [TX] sending 0x4c
  [RX] byte 3: 0x4c ('L')  ✓
  [TX] sending 0x4f
  [RX] byte 4: 0x4f ('O')  ✓
  [TX] sending 0x0a
  [RX] byte 5: 0x0a ('.')  ✓
  ─────────────────────────────────────
  Bytes sent: 6  Passed: 6  Failed: 0
  ✓  PASS — all bytes transmitted and received correctly!
```

Each byte is transmitted serially on `tx`, received and reassembled on `rx` (looped back directly), and compared against the expected value. All 6 bytes of `"HELLO\n"` passed.

The hex values map directly to ASCII:

| Byte | Hex | ASCII |
|------|-----|-------|
| 0 | `0x48` | `H` |
| 1 | `0x45` | `E` |
| 2 | `0x4C` | `L` |
| 3 | `0x4C` | `L` |
| 4 | `0x4F` | `O` |
| 5 | `0x0A` | `\n` |

---

## How to Run

### Docker (recommended — no install needed)

```bash
docker build -t uart-sim .
docker run --rm uart-sim
```

### Icarus Verilog (local)

```bash
# macOS
brew install icarus-verilog

# Ubuntu/Debian
sudo apt install iverilog
```

```bash
./run.sh
# or manually:
iverilog -o sim_uart uart_tb.v uart_tx.v uart_rx.v
vvp sim_uart
```

---

## Tools

- [Icarus Verilog](https://github.com/steveicarus/iverilog) — open-source Verilog simulator
- VCD waveform output (`uart_wave.vcd`) — open with [GTKWave](http://gtkwave.sourceforge.net/) to see the serial bitstream bit by bit
