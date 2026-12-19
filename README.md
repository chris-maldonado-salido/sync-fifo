# Parameterized Synchronous FIFO

The purpose of this project is to apply the verification skill set I've built to a simple 
design as an exercise of the full verification workflow.

As of right now, this is what I aim to accomplish:
- Write the RTL from scratch
- Build a verification plan
- Directed TB
- OOP TB
- UVM TB
- Assertions
- Functional coverage and closure
- Regression scripts
- Bug injection

In the past, I wrote all my RTL and TBs in EDA Playground, but I wanted to work with
Verilator in VS Code and practice version control with Git. EDA Playground has no Git
or CI support and only limited scripting, so a local setup made it easier to build 
regression scripts and automation. The trade-off is that Verilator is a 2-state simulator
and can't show X values, so the TBs I am writing are also being tested on EDA Playground
using the Aldec Riviera-PRO simulator.
