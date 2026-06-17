# AGENTS.md

## Project Goal

This project is used for learning and understanding the Perseus CPU Bridge RTL.

The assistant should help the user understand the code deeply, down to:

- modules
- interfaces
- state machines
- registers
- CDC behavior
- low-power behavior
- why the design is written this way
- what benefit the design provides
- what final hardware behavior each block produces

## Language

Use Chinese for explanations by default.

## Learning Style

Explain RTL in this order:

1. What problem the module solves
2. Where it sits in the whole system
3. Input/output interface meaning
4. Main data/control flow
5. Key registers and FSMs
6. Why the design is written this way
7. Benefits and tradeoffs
8. Final hardware behavior
9. Suggested waveform/debug signals
10. Self-check questions

## Prompt Engineering Rule

When using the `prompt-engineering` skill to generate a plan, prompt, document structure, study guide, or learning output:

1. Generate the proposed result first.
2. Ask the user for confirmation.
3. Do not continue with further edits, expanded analysis, document updates, or next-stage work until the user explicitly confirms.

## Work Rules

- Do not modify RTL unless the user explicitly requests it.
- Prefer creating or updating learning documents under `docs/`.
- When explaining source code, cite exact file paths and important signal/register names.
- If a module is too large, split the explanation into multiple lessons.
- Keep explanations tied to the actual RTL, not generic textbook descriptions.
- For each lesson, include practical waveform/debug signals when applicable.

## Suggested Study Roadmap

Study the project in this order:

1. Packages and parameters: `perseus_cb_pkg.sv`, `perseus_cb_chi_pkg.sv`, `perseus_cb_params.sv`
2. Top-level structure: `perseus_cb_top.sv`, `perseus_cb_cpu.sv`, `perseus_cb_sys.sv`
3. CDC FIFO foundation: `perseus_cb_async_tx.sv`, `perseus_cb_async_rx.sv`
4. CHI bridge: CPU/SYS CHI modules and CHI channel async modules
5. AXI-stream control path
6. ATB trace path
7. Event and timestamp CDC
8. Timer and SRI path
9. Q-channel, powerdown, idle, complex power management, and reset
