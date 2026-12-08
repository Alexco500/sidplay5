#include <CoreFoundation/CoreFoundation.h>
#include <CoreServices/CoreServices.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum {
    metadataOffset = 0x16,
    metadataFieldLength = 32,
    metadataFieldCount = 3,
    metadataEndOffset = metadataOffset + metadataFieldLength * metadataFieldCount
};

static size_t fieldLength(const UInt8 *bytes, size_t capacity)
{
    const UInt8 *terminator = memchr(bytes, 0, capacity);
    return terminator ? (size_t)(terminator - bytes) : capacity;
}

static Boolean readV5Fields(const UInt8 *header, const UInt8 *fields[], size_t lengths[])
{
    const UInt8 *cursor = header + metadataOffset;
    const UInt8 *end = header + metadataEndOffset;
    for (size_t index = 0; index < metadataFieldCount; ++index) {
        if (index != 0) {
            while (cursor < end && *cursor == 0) ++cursor;
        }
        const size_t remaining = (size_t)(end - cursor);
        const size_t length = fieldLength(cursor, remaining);
        if (length == 0 || (length == remaining && index + 1 < metadataFieldCount)) {
            return FALSE;
        }
        fields[index] = cursor;
        lengths[index] = length;
        cursor += length;
    }
    return TRUE;
}

static CFStringRef createMetadataString(const UInt8 *bytes, size_t length)
{
    CFStringRef string = CFStringCreateWithBytes(NULL, bytes, (CFIndex)length, kCFStringEncodingUTF8, false);
    return string ? string : CFStringCreateWithBytes(NULL, bytes, (CFIndex)length, kCFStringEncodingISOLatin1, false);
}


Boolean GetMetadataForFile(void* thisInterface, 
			   CFMutableDictionaryRef attributes, 
			   CFStringRef contentTypeUTI,
			   CFStringRef pathToFile)
{
	// read file header
	if (pathToFile == NULL || CFStringGetLength(pathToFile) == 0) {
		return FALSE;
	}

	CFIndex pathLength = CFStringGetLength(pathToFile);
	for (CFIndex index = 0; index < pathLength; index++) {
		if (CFStringGetCharacterAtIndex(pathToFile, index) == 0) {
			return FALSE;
		}
	}

	CFIndex filenameSize = CFStringGetMaximumSizeOfFileSystemRepresentation(pathToFile);
	if (filenameSize <= 0) {
		return FALSE;
	}

	char* filename = malloc((size_t)filenameSize);
	if (filename == NULL) {
		return FALSE;
	}
	if (!CFStringGetFileSystemRepresentation(pathToFile, filename, filenameSize)) {
		free(filename);
		return FALSE;
	}
	UInt8 filebuffer[0x7c];
	
	FILE* fp = fopen( filename, "rb" );
	free(filename);

	if ( fp == NULL ) {
		return FALSE;
	}

    const size_t bytesRead = fread(filebuffer, 1, sizeof(filebuffer), fp);
    fclose(fp);
    if (bytesRead < metadataEndOffset ||
        (memcmp(filebuffer, "PSID", 4) != 0 && memcmp(filebuffer, "RSID", 4) != 0)) {
        return FALSE;
    }

    const unsigned short subTuneCount = (filebuffer[0x0e] << 8) | filebuffer[0x0f];
    const unsigned short defaultSubtune = (filebuffer[0x10] << 8) | filebuffer[0x11];
    const Boolean isV5 = filebuffer[4] == 0 && filebuffer[5] == 5;
    const UInt8 *fields[metadataFieldCount];
    size_t lengths[metadataFieldCount];
    if (!isV5 || !readV5Fields(filebuffer, fields, lengths)) {
        for (size_t index = 0; index < metadataFieldCount; ++index) {
            fields[index] = filebuffer + metadataOffset + index * metadataFieldLength;
            lengths[index] = fieldLength(fields[index], metadataFieldLength);
        }
    }

    CFStringRef titleStringRef = createMetadataString(fields[0], lengths[0]);
    CFStringRef authorStringRef = createMetadataString(fields[1], lengths[1]);
    CFStringRef releasedStringRef = createMetadataString(fields[2], lengths[2]);

	// create CFNumbers from subtune info
	unsigned short tmp = subTuneCount;
	CFNumberRef subTuneCountRef = CFNumberCreate( NULL, kCFNumberShortType, &tmp );
	tmp = defaultSubtune;
	CFNumberRef defaultSubtuneRef = CFNumberCreate( NULL, kCFNumberShortType, &tmp );
	
	// create single-item author array
	CFMutableArrayRef authorsArray = CFArrayCreateMutable(kCFAllocatorDefault, 1, &kCFTypeArrayCallBacks);
	CFArrayAppendValue(authorsArray, authorStringRef);

	// set all attribute key/value pairs
    CFDictionarySetValue(attributes, kMDItemTitle, titleStringRef);
    CFDictionarySetValue(attributes, kMDItemComposer, authorStringRef);
	CFDictionarySetValue(attributes, kMDItemAuthors, authorsArray);
    CFDictionarySetValue(attributes, CFSTR("org_sidmusic_Released"), releasedStringRef);
    CFDictionarySetValue(attributes, CFSTR("org_sidmusic_SubtuneCount"), subTuneCountRef);
    CFDictionarySetValue(attributes, CFSTR("org_sidmusic_DefaultSubtune"), defaultSubtuneRef);

	CFRelease(titleStringRef);
	CFRelease(authorStringRef);
	CFRelease(authorsArray);
	CFRelease(releasedStringRef);
	CFRelease(subTuneCountRef);
	CFRelease(defaultSubtuneRef);

    return TRUE;
}
