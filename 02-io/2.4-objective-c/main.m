#import <Foundation/Foundation.h>
#include <stdio.h>

static NSOrderedSet<NSString *> *readList(NSString *path, NSError **error) {
    NSString *contents = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:error];
    if (contents == nil) {
        return nil;
    }

    NSMutableOrderedSet<NSString *> *items = [NSMutableOrderedSet orderedSet];
    for (NSString *rawLine in [contents componentsSeparatedByString:@"\n"]) {
        NSString *line = [rawLine hasSuffix:@"\r"]
            ? [rawLine substringToIndex:rawLine.length - 1]
            : rawLine;
        if (line.length != 0) {
            [items addObject:line];
        }
    }
    return items;
}

static BOOL writeList(NSArray<NSString *> *items, NSString *folder, NSString *filename, NSError **error) {
    NSString *contents = [items componentsJoinedByString:@"\n"];
    if (items.count != 0) {
        contents = [contents stringByAppendingString:@"\n"];
    }
    NSString *path = [folder stringByAppendingPathComponent:filename];
    return [contents writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:error];
}

static int printError(NSError *error) {
    fprintf(stderr, "%s\n", error.localizedDescription.UTF8String);
    return 1;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 4) {
            fprintf(stderr, "usage: compare-lists first.txt second.txt output-directory\n");
            return 1;
        }

        NSError *error = nil;
        NSOrderedSet<NSString *> *first = readList([NSString stringWithUTF8String:argv[1]], &error);
        if (first == nil) {
            return printError(error);
        }
        NSOrderedSet<NSString *> *second = readList([NSString stringWithUTF8String:argv[2]], &error);
        if (second == nil) {
            return printError(error);
        }

        NSMutableArray<NSString *> *common = [NSMutableArray array];
        NSMutableArray<NSString *> *firstOnly = [NSMutableArray array];
        NSMutableArray<NSString *> *secondOnly = [NSMutableArray array];
        for (NSString *item in first) {
            NSMutableArray<NSString *> *destination = [second containsObject:item] ? common : firstOnly;
            [destination addObject:item];
        }
        for (NSString *item in second) {
            if (![first containsObject:item]) {
                [secondOnly addObject:item];
            }
        }

        NSString *folder = [NSString stringWithUTF8String:argv[3]];
        NSFileManager *files = [NSFileManager defaultManager];
        if (![files createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:&error]
            || !writeList(common, folder, @"common.txt", &error)
            || !writeList(firstOnly, folder, @"first-only.txt", &error)
            || !writeList(secondOnly, folder, @"second-only.txt", &error)) {
            return printError(error);
        }

        printf("common: %lu\nfirst only: %lu\nsecond only: %lu\n",
               (unsigned long)common.count, (unsigned long)firstOnly.count, (unsigned long)secondOnly.count);
        return 0;
    }
}
