# Deadlock stress results | 31 December 2026

[One-page PDF](NoC_QuestaSim_Stress_Report.pdf) · [QuestaSim summary](summary.txt) · [Routing model](route_model.txt) · [Testbench and commands](../../verification/deadlock/)

QuestaSim 2021.1 reported zero errors and zero warnings in all five runs. Each seed completed 48 batches, 3,840 packets and 37,440 flits. All 240 batch records and five final counter records matched Verilator 5.054 on reference revision 934073e6f3d749c0b797f3e4ee651e61c870f896. The totals count each workload once.

The following extracts retain DRAIN and PASS lines from the QuestaSim transcripts, without simulator banners or local paths.

[Seed 5020](stress_5020.txt) · [Seed 5021](stress_5021.txt) · [Seed 5022](stress_5022.txt) · [Seed 5023](stress_5023.txt) · [Seed 5024](stress_5024.txt)

The longest batch took 1,331 cycles. The longest stream delivery gap was 1,303 cycles. All batches drained, including 3,071 directional grants from VC0 to adaptive VCs and 5,752 in the reverse direction across the suite. No deadlock was observed. These results do not prove deadlock freedom for every reachable RTL state or change the Iteration 6 code coverage figure.
