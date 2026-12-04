
/*********************************** /
@Operações CP15 baseadas em C0
/*********************************** /
@MRC p15, 0, <Rd>, c0, c0, 0 ; Read Main ID Register
@MRC p15, 0, <Rd>, c0, c0, 1 ; Read Cache Type Register
@MRC p15, 0, <Rd>, c0, c0, 2 ; Read TCM Type Register
@MRC p15, 0, <Rd>, c0, c0, 3 ; Read TLB Type Register
@MRC p15, 0, <Rd>, c0, c0, 5 ; Read Multiprocessor ID Register
@MRC p15, 0, <Rd>, c0, c1, 0 ; Read Processor Feature Register 0
@MRC p15, 0, <Rd>, c0, c1, 1 ; Read Processor Feature Register 1
@MRC p15, 0, <Rd>, c0, c1, 2 ; Read Debug Feature Register 0
@MRC p15, 0, <Rd>, c0, c1, 3 ; Read Auxiliary Feature Register 0
@MRC p15, 0, <Rd>, c0, c1, 4 ; Read Memory Model Feature Register 0
@MRC p15, 0, <Rd>, c0, c1, 5 ; Read Memory Model Feature Register 1
/***********************************/







