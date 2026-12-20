#import <Foundation/Foundation.h>
#include "ios_shortcuts.h"

namespace IosShortcuts
{
// Choose from List shows dictionary keys and outputs the selected value.
// The value is ready for LiveContainer's open-url query item, without wrapping.
std::string Dictionary(const Entries& games)
{
    @autoreleasepool {
        NSMutableDictionary *result = [NSMutableDictionary dictionary];
        NSCharacterSet *space = [NSCharacterSet whitespaceAndNewlineCharacterSet];
        auto label = ^NSString *(const std::string& title) {
            NSString *name = [[NSString stringWithUTF8String:title.c_str()] precomposedStringWithCanonicalMapping];
            name = [name stringByTrimmingCharactersInSet:space];
            return name.length ? name : @"Game";
        };
        NSCountedSet *names = [NSCountedSet set];
        for (const auto& entry : games) [names addObject:label(entry.first)];
        for (const auto& entry : games)
        {
            NSString *name = label(entry.first);
            NSString *key = name;
            if ([names countForObject:name] > 1 || result[key])
            {
                NSString *suffix = [NSString stringWithUTF8String:entry.second.substr(entry.second.size() - 6).c_str()];
                key = [NSString stringWithFormat:@"%@ · %@", name, suffix];
                for (unsigned i = 2; result[key]; ++i)
                    key = [NSString stringWithFormat:@"%@ · %@ (%u)", name, suffix, i];
            }
            NSData *link = [NSData dataWithBytes:entry.second.data() length:entry.second.size()];
            result[key] = [link base64EncodedStringWithOptions:0];
        }
        NSData *data = [NSJSONSerialization dataWithJSONObject:result options:NSJSONWritingSortedKeys error:nil];
        if (!data) return {};
        return std::string(static_cast<const char*>(data.bytes), data.length);
    }
}

bool Publish(const std::string& documents, const std::string& json)
{
    @autoreleasepool {
        if (documents.empty() || json.empty()) return false;
        NSString *base = [NSString stringWithUTF8String:documents.c_str()];
        if (!base) return false;
        NSString *folder = [base stringByAppendingPathComponent:@"FullDex Shortcuts"];
        NSFileManager *manager = NSFileManager.defaultManager;
        NSDictionary *dir = [manager attributesOfItemAtPath:folder error:nil];
        if (dir ? ![dir.fileType isEqualToString:NSFileTypeDirectory] :
            ![manager createDirectoryAtPath:folder withIntermediateDirectories:NO attributes:nil error:nil]) return false;
        NSString *path = [folder stringByAppendingPathComponent:@"FullDex-Games.json"];
        NSData *data = [NSData dataWithBytes:json.data() length:json.size()];
        // Refresh on library changes, keeping the folder bookmark valid.
        NSDictionary *attrs = [manager attributesOfItemAtPath:path error:nil];
        if (attrs && ![attrs.fileType isEqualToString:NSFileTypeRegular]) return false;
        if (attrs && attrs.fileSize == data.length && [data isEqualToData:[NSData dataWithContentsOfFile:path]]) return true;
        return [data writeToFile:path options:NSDataWritingAtomic error:nil];
    }
}
}
