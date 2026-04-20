#include <stdio.h>
#include <math.h>

extern "C" long my_printf(const char *format, ...);

int main()
{
    // my_printf("Literal: Test\n");
    // my_printf("Number: %d\n", -1);
    // my_printf("Unsigned: %u\n", -1);
    // my_printf("Numbers: %d %d %d %d %d %d %d %d %d\n", 1, 2, 3, 4, 5, 6, 7, 8, 9);
    // my_printf("Symbol: %c\n", 'A');
    // my_printf("Symbol: %c\n", 33);
    // my_printf("String: %s\n", "Hello");
    // my_printf("NULL string: %s\n", NULL);
    // my_printf("Hex: %X\n", 3802);
    // my_printf("Hex: %x\n", 255);
    // my_printf("Binary: %b\n", 100);
    // my_printf("Octal: %o\n", 255);
    // my_printf("Ptr: %p\n", 0xabcd);
    // my_printf("NULL ptr: %p\n", 0);
    // my_printf("Percent: %%\n");
    // my_printf("Float: %f\n", 7.0707);
    // my_printf("Floats: %f %f %f %f %f %f %f\n", 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7);
    // my_printf("NAN: %f\n", NAN);
    // my_printf("INFINITY: %f\n", INFINITY);
    my_printf("Hi, %s my %x %d %o in %c is the %f %fwork? plzz\n %d %s %x %d %% %c\n %d %s %x %d %% %c\n", "numbers", 100, 100, 100, '$', INFINITY, NAN, -1, "love", 3802, 100, 33, -1, "love", 3802, 100, 33);
    return 0;
}