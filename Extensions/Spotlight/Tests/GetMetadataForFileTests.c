#include <CoreFoundation/CoreFoundation.h>
#include <CoreServices/CoreServices.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

Boolean GetMetadataForFile(void *, CFMutableDictionaryRef, CFStringRef, CFStringRef);

static int checkPath(const char *filename, Boolean expectedResult)
{
    CFStringRef path = filename == NULL ? NULL : CFStringCreateWithFileSystemRepresentation(NULL, filename);
    CFMutableDictionaryRef attributes = CFDictionaryCreateMutable(NULL, 0,
        &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    Boolean result = GetMetadataForFile(NULL, attributes, NULL, path);
    CFStringRef title = CFDictionaryGetValue(attributes, kMDItemTitle);
    int passed = result == expectedResult &&
        (!expectedResult || (title != NULL && CFStringCompare(title, CFSTR("Test SID"), 0) == kCFCompareEqualTo));

    if (!passed) {
        fprintf(stderr, "Unexpected importer result for %s\n", filename == NULL ? "NULL" : filename);
    }
    CFRelease(attributes);
    if (path != NULL) {
        CFRelease(path);
    }
    return passed;
}

static int writeTune(const char *filename)
{
    unsigned char header[0x7c] = {0};
    memcpy(header, "PSID", 4);
    memcpy(header + 0x16, "Test SID", 8);
    FILE *file = fopen(filename, "wb");
    if (file == NULL) {
        return 0;
    }
    int written = fwrite(header, 1, sizeof(header), file) == sizeof(header);
    return fclose(file) == 0 && written;
}

int main(void)
{
    char directory[] = "/tmp/sidplay-spotlight-XXXXXX";
    if (mkdtemp(directory) == NULL) {
        return 1;
    }

    char asciiPath[1024];
    char unicodePath[1024];
    snprintf(asciiPath, sizeof(asciiPath), "%s/ASCII.sid", directory);
    snprintf(unicodePath, sizeof(unicodePath), "%s/Música-🎵.sid", directory);

    int passed = writeTune(asciiPath) && writeTune(unicodePath);
    if (passed) {
        passed = checkPath(asciiPath, TRUE) &&
            checkPath(unicodePath, TRUE) &&
            checkPath(NULL, FALSE) &&
            checkPath("", FALSE);
    }

    unlink(asciiPath);
    unlink(unicodePath);
    rmdir(directory);
    return passed ? 0 : 1;
}
