#import "Localization.h"
#import "Preferences.h"
#import "../UI/Assets.h"

#import <UIKit/UIKit.h>

NSString * const YTKACELanguageKey = @"YTKACE.Preference.Language";

NSArray<NSString *> *YTKACEAvailableLanguages(void) {
    // sideload IPA 빌드는 en/ko 외 언어팩을 지우므로(Scripts/strip-extras.sh),
    // 실제로 번들에 들어 있는 언어만 목록에 노출한다.
    static NSArray<NSString *> *languages;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSArray<NSString *> *all = @[@"system", @"en", @"ar", @"ckb", @"de", @"es", @"fr", @"it",
                                     @"ja", @"ko", @"pl", @"pt-BR", @"ru", @"tr", @"uk", @"vi", @"zh-Hans", @"zh-Hant"];
        NSBundle *bundle = YTKACEAssetsBundle();
        if (bundle == nil) {
            languages = all;
            return;
        }
        NSMutableArray<NSString *> *present = [NSMutableArray array];
        for (NSString *code in all) {
            if ([code isEqualToString:@"system"] || [code isEqualToString:@"en"]) {
                [present addObject:code];
                continue;
            }
            NSString *directory = [bundle.resourcePath stringByAppendingPathComponent:
                [NSString stringWithFormat:@"%@.lproj", code]];
            if ([NSFileManager.defaultManager fileExistsAtPath:directory]) [present addObject:code];
        }
        languages = [present copy];
    });
    return languages;
}

NSString *YTKACELanguageDisplayName(NSString *code) {
    if ([code isEqualToString:@"system"]) return @"System";
    static NSDictionary<NSString *, NSString *> *names;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        names = @{
            @"en": @"English",
            @"ar": @"العربية",
            @"ckb": @"کوردی",
            @"de": @"Deutsch",
            @"es": @"Español",
            @"fr": @"Français",
            @"it": @"Italiano",
            @"ja": @"日本語",
            @"ko": @"한국어",
            @"pl": @"Polski",
            @"pt-BR": @"Português (Brasil)",
            @"ru": @"Русский",
            @"tr": @"Türkçe",
            @"uk": @"Українська",
            @"vi": @"Tiếng Việt",
            @"zh-Hans": @"简体中文",
            @"zh-Hant": @"繁體中文"
        };
    });
    return names[code] ?: code;
}

static NSString *YTKACEPreferredLanguage(void) {
    id stored = YTKACEPreferenceObject(YTKACELanguageKey);
    NSString *choice = [stored isKindOfClass:NSString.class] ? stored : @"system";
    NSArray<NSString *> *available = YTKACEAvailableLanguages();
    // 저장된 언어의 팩이 빌드에서 제거된 경우에는 시스템 설정을 따른다.
    if (![choice isEqualToString:@"system"] && [available containsObject:choice]) return choice;

    for (NSString *preferred in NSLocale.preferredLanguages) {
        NSString *code = preferred;
        if ([code hasPrefix:@"zh-Hans"] || [code hasPrefix:@"zh-CN"] ||
            [code hasPrefix:@"zh-SG"]) {
            code = @"zh-Hans";
        } else if ([code hasPrefix:@"zh"]) {
            code = @"zh-Hant";
        } else if ([code hasPrefix:@"pt"]) {
            code = @"pt-BR";
        } else {
            NSRange separator = [code rangeOfString:@"-"];
            if (separator.location != NSNotFound) {
                code = [code substringToIndex:separator.location];
            }
        }
        if ([available containsObject:code]) return code;
    }
    return @"en";
}

static NSDictionary<NSString *, NSString *> *YTKACEStringsForLanguage(NSString *code) {
    NSBundle *bundle = YTKACEAssetsBundle();
    if (bundle == nil) return nil;
    NSString *path = [bundle pathForResource:@"Localizable"
                                      ofType:@"strings"
                                 inDirectory:nil
                             forLocalization:code];
    if (path == nil) {
        path = [bundle.resourcePath stringByAppendingPathComponent:
            [NSString stringWithFormat:@"%@.lproj/Localizable.strings", code]];
    }
    return [NSDictionary dictionaryWithContentsOfFile:path];
}

static NSDictionary<NSString *, NSString *> *YTKACEActiveStrings;
static NSString *YTKACEActiveLanguage;

// YTKACELocalized 는 다운로드 큐 등 백그라운드 스레드에서도 호출되므로 캐시를 잠근다.
void YTKACEResetLocalizationCache(void) {
    @synchronized (YTKACELanguageKey) {
        YTKACEActiveStrings = nil;
        YTKACEActiveLanguage = nil;
    }
}

NSString *YTKACELocalized(NSString *key) {
    if (key.length == 0) return key;
    NSString *language = YTKACEPreferredLanguage();
    NSDictionary<NSString *, NSString *> *strings;
    @synchronized (YTKACELanguageKey) {
        if (![language isEqualToString:YTKACEActiveLanguage]) {
            YTKACEActiveLanguage = language;
            YTKACEActiveStrings = YTKACEStringsForLanguage(language);
        }
        strings = YTKACEActiveStrings;
    }
    NSString *value = strings[key];
    return value.length != 0 ? value : key;
}

// The hl YouTube's own requests carry: the language its UI is shown in, in YouTube's codes.
// YouTube picks a video's default audio track by it (original audio unless a dub is in it).
NSString *YTKACEYouTubeRequestLanguage(void) {
    NSString *code = NSBundle.mainBundle.preferredLocalizations.firstObject ?: NSLocale.preferredLanguages.firstObject;
    code = [code stringByReplacingOccurrencesOfString:@"_" withString:@"-"];
    if (code.length == 0) return @"en";
    NSString *language = [code componentsSeparatedByString:@"-"].firstObject.lowercaseString;
    NSString *rest = code.length > language.length ? [code substringFromIndex:language.length + 1] : @"";
    if ([language isEqualToString:@"zh"]) {
        if ([rest containsString:@"HK"]) return @"zh-HK";
        return [rest containsString:@"Hant"] || [rest containsString:@"TW"] ? @"zh-TW" : @"zh-CN";
    }
    if ([language isEqualToString:@"pt"]) return [rest containsString:@"PT"] ? @"pt-PT" : @"pt";
    if ([language isEqualToString:@"es"]) return rest.length == 0 || [rest containsString:@"ES"] ? @"es" : @"es-419";
    if ([language isEqualToString:@"en"]) return [rest containsString:@"GB"] ? @"en-GB" : @"en";
    if ([language isEqualToString:@"fr"]) return [rest containsString:@"CA"] ? @"fr-CA" : @"fr";
    if ([language isEqualToString:@"he"]) return @"iw";
    if ([language isEqualToString:@"nb"]) return @"no";
    return language;
}
