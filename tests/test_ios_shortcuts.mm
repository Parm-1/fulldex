// Foundation CLI test. Exercise the same JSON and file writer as the iPad guest.
#import <Foundation/Foundation.h>
#include "ios_shortcuts.h"
#include <cassert>
#include <set>

int main(int argc, char **argv)
{
    @autoreleasepool {
        assert(argc == 2);
        const std::string root = "/sample/private/roms";
        Launcher::Game one;
        one.rom = root + "/A/Original.nds";
        one.known = true;
        one.code = "IPKE";
        one.customName = "Étoile \"Gold\"";
        auto two = one;
        two.rom = root + "/B/Original.nds";
        two.hack = true;
        auto other = one;
        other.rom = root + "/Silver.nds";
        other.code = "IPGE";
        other.customName = "Silver";
        std::vector<Launcher::Game> games{one, two, other};
        for (int i = 0; i < 7; ++i)
        {
            auto bad = one;
            bad.rom += std::to_string(i);
            if (i == 0) bad.hidden = true;
            if (i == 1) bad.problem = "broken";
            if (i == 2) bad.known = false;
            if (i == 3) bad.comingSoon = true;
            if (i == 4) bad.rom.clear();
            if (i == 5) bad.addRom = true;
            if (i == 6) bad.needsSetup = true;
            games.push_back(bad);
        }
        assert(IosShortcuts::Games({one, one}, root).empty());
        const auto json = IosShortcuts::Dictionary(IosShortcuts::Games(games, root));
        assert(json.find("private") == std::string::npos && json.find(".nds") == std::string::npos);
        NSData *raw = [NSData dataWithBytes:json.data() length:json.size()];
        NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:raw options:0 error:nil];
        assert(dict.count == 3 && dict[@"Silver"]);
        std::set<int> matches;
        for (NSString *title in dict)
        {
            assert([title isEqualToString:@"Silver"] || [title hasPrefix:@"Étoile \"Gold\" · "]);
            NSData *bytes = [[NSData alloc] initWithBase64EncodedString:dict[title] options:0];
            assert(bytes.length == 34);
            std::string link(static_cast<const char*>(bytes.bytes), bytes.length);
            matches.insert(IosGameLink::Resolve(link, games, root));
        }
        assert(matches == std::set<int>({0,1,2}));
        std::reverse(games.begin(), games.end());
        assert(json == IosShortcuts::Dictionary(IosShortcuts::Games(games, root)));
        assert(IosShortcuts::Publish(argv[1], json));
        auto empty = IosShortcuts::Dictionary({});
        assert(empty == "{}" && IosShortcuts::Publish(argv[1], empty));
        NSString *path = [[NSString stringWithUTF8String:argv[1]] stringByAppendingPathComponent:@"FullDex Shortcuts/FullDex-Games.json"];
        assert([[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] isEqualToString:@"{}"]);
        assert(IosShortcuts::Publish(argv[1], json));
        assert([[NSData dataWithContentsOfFile:path] isEqualToData:raw]);
        puts("FullDex catalog writer and exact game link round trip passed");
    }
}
