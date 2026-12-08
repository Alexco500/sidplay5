#include <CoreFoundation/CoreFoundation.h>
#include <CoreServices/CoreServices.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

Boolean GetMetadataForFile(void *, CFMutableDictionaryRef, CFStringRef, CFStringRef);

static int checkPath(const char *filename, Boolean expectedResult,
                     CFStringRef expectedTitle, CFStringRef expectedAuthor, CFStringRef expectedRelease)
{
    CFStringRef path = filename == NULL ? NULL : CFStringCreateWithFileSystemRepresentation(NULL, filename);
    CFMutableDictionaryRef attributes = CFDictionaryCreateMutable(NULL, 0,
        &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    Boolean result = GetMetadataForFile(NULL, attributes, NULL, path);
    CFStringRef title = CFDictionaryGetValue(attributes, kMDItemTitle);
    CFStringRef author = CFDictionaryGetValue(attributes, kMDItemComposer);
    CFStringRef release = CFDictionaryGetValue(attributes, CFSTR("org_sidmusic_Released"));
    int passed = result == expectedResult && (!expectedResult ||
        (title != NULL && CFEqual(title, expectedTitle) &&
         author != NULL && CFEqual(author, expectedAuthor) &&
         release != NULL && CFEqual(release, expectedRelease)));

    if (!passed) {
        fprintf(stderr, "Unexpected importer result for %s\n", filename == NULL ? "NULL" : filename);
    }
    CFRelease(attributes);
    if (path != NULL) {
        CFRelease(path);
    }
    return passed;
}

static int writeTune(const char *filename, Boolean version5)
{
    unsigned char header[0x7c] = {0};
    memcpy(header, "PSID", 4);
    header[5] = version5 ? 5 : 2;
    if (version5) {
        const char metadata[] = "Pinball Fantasies - Billion Dollar Gameshow\0\0"
                                "Benjamin Dibbert (Nordischsound)\0"
                                "2022 Hokuto Force";
        memcpy(header + 0x16, metadata, sizeof(metadata));
    } else {
        memcpy(header + 0x16, "Test SID", 8);
        memcpy(header + 0x36, "Test Author", 11);
        memcpy(header + 0x56, "Test Release", 12);
    }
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

    const int passed = writeTune(asciiPath, FALSE) && writeTune(unicodePath, TRUE) &&
        checkPath(asciiPath, TRUE, CFSTR("Test SID"), CFSTR("Test Author"), CFSTR("Test Release")) &&
        checkPath(unicodePath, TRUE, CFSTR("Pinball Fantasies - Billion Dollar Gameshow"),
                  CFSTR("Benjamin Dibbert (Nordischsound)"), CFSTR("2022 Hokuto Force")) &&
        checkPath(NULL, FALSE, NULL, NULL, NULL) &&
        checkPath("", FALSE, NULL, NULL, NULL);

    unlink(asciiPath);
    unlink(unicodePath);
    rmdir(directory);
    return passed ? 0 : 1;
}
