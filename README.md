**H-Cert: Parallelism For Bit-Exact One-Pole IIR Filters**

This is the repository for the H-Cert RTL. All math/algorithm/architecture details can be found in the paper, /paper/HCertDraft1.pdf

Repo navigation:

simulation/ - python script for generating test vectors. LLM generated.

rtl/ - all of the VHDL code for this implementation, including a couple testbenches and .ghw waveforms. Makefile set up to use GHDL for analysis, elaboration, and simulation. All VHDL was handwritten by me, partially as a learning exercise to really gain a good grasp of digital design and FSMs in VHDL. 

prototyping/ - a deprecated sandbox I used in the early stages of the research to verify bit-exactness on prototyped filters in Python. Uses old K-Map implementation, does not fully implement H-Cert.

paper/ - All relevant LaTeX files for the paper, as well as the current draft of the paper itself.

docs/ - Some LLM generated resources on prior art and explanations for how the design works. /docs/Chapter1_ParallelOnePole_HCert.pdf is also a good explanation of the algorithm. /docs/Reports/ contains all of the Vivado synthesis and implementation reports, including STA and utilization.
