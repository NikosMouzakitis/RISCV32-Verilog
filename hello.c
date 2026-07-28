// hello.c — first real C program (no division: RV32I has no div instruction).
#define IO_PUTC (*(volatile char *)0x10000000)

void putchar_(char c) { IO_PUTC = c; }
void print(const char *s) { while (*s) putchar_(*s++); }

int sum_to(int n) {
    int s = 0;
    for (int i = 1; i <= n; i++) s += i;
    return s;
}

// print a small non-negative int without using / or %
void print_int(int v) {
    char buf[12];
    int n = 0;
    if (v == 0) { putchar_('0'); return; }
    while (v > 0) {
        // v % 10 and v / 10 via repeated subtraction (no div instruction)
        int q = 0, r = v;
        while (r >= 10) { r -= 10; q++; }
        buf[n++] = '0' + r;
        v = q;
    }
    while (n > 0) putchar_(buf[--n]);
}

int main(void) {
    print("Hello from RV32I!\n");
    print("sum 1..10 = ");
    print("This is a test\nNikos\n");
//    print_int(sum_to(10));   // 55
    putchar_('\n');
    return 0;
}
