#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

__attribute__((used, section("__DATA,__data"))) static char kVerifyUrlBuf[128] = "HEU_VERIFY_URL_PLACEHOLDER";
__attribute__((used, section("__DATA,__data"))) static char kAppIdBuf[64]      = "HEU_APP_ID_PLACEHOLDER";

static NSString *const kSavedKeyPref = @"HEU_SAVED_LICENSE_KEY";

static UIViewController *TopViewController(void) {
    UIWindow *keyWin = nil;
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *w in ws.windows) {
                if (w.isKeyWindow) { keyWin = w; break; }
            }
            if (!keyWin) keyWin = ws.windows.firstObject;
            if (keyWin) break;
        }
    }
    if (!keyWin) {
        for (UIWindow *w in [UIApplication sharedApplication].windows) {
            if (w.isKeyWindow) { keyWin = w; break; }
        }
        if (!keyWin) keyWin = [UIApplication sharedApplication].windows.firstObject;
    }
    UIViewController *vc = keyWin.rootViewController;
    while (vc.presentedViewController) {
        vc = vc.presentedViewController;
    }
    return vc;
}

static void ShowKeyDialog(NSString *statusMsg);

static void VerifyKeyWithServer(NSString *inputKey) {
    NSString *verifyUrl = [NSString stringWithUTF8String:kVerifyUrlBuf];
    NSString *appId     = [NSString stringWithUTF8String:kAppIdBuf];

    if ([verifyUrl hasPrefix:@"HEU_VERIFY_URL"] || verifyUrl.length < 10) {
        ShowKeyDialog(@"Chưa cấu hình máy chủ Key cho bản mod này.");
        return;
    }

    NSString *hwid = [[[UIDevice currentDevice] identifierForVendor] UUIDString] ?: @"UNKNOWN-IOS";
    NSDictionary *payload = @{
        @"app_id": appId,
        @"key": inputKey,
        @"hwid": hwid
    };

    NSData *bodyData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:verifyUrl]];
    req.HTTPMethod = @"POST";
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    req.HTTPBody = bodyData;
    req.timeoutInterval = 15.0;

    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *res, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err || !data) {
                ShowKeyDialog(@"Không kết nối được tới máy chủ Key. Kiểm tra mạng và thử lại.");
                return;
            }
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            BOOL ok = [json[@"ok"] boolValue];
            NSString *msg = json[@"message"] ?: @"Key không hợp lệ hoặc đã hết hạn.";
            if (ok) {
                [[NSUserDefaults standardUserDefaults] setObject:inputKey forKey:kSavedKeyPref];
                [[NSUserDefaults standardUserDefaults] synchronize];
            } else {
                [[NSUserDefaults standardUserDefaults] removeObjectForKey:kSavedKeyPref];
                ShowKeyDialog(msg);
            }
        });
    }] resume];
}

static void ShowKeyDialog(NSString *statusMsg) {
    UIViewController *vc = TopViewController();
    if (!vc) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            ShowKeyDialog(statusMsg);
        });
        return;
    }

    NSString *msg = statusMsg.length > 0 ? statusMsg : @"Nhập Key kích hoạt để tiếp tục:";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Kích Hoạt Bản Quyền"
                                                                   message:msg
                                                            preferredStyle:UIAlertControllerStyleAlert];
    alert.view.tintColor = [UIColor colorWithRed:1.0 green:0.118 blue:0.22 alpha:1.0];

    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"HEU-XXXX-XXXX-XXXX";
        tf.text = [[NSUserDefaults standardUserDefaults] stringForKey:kSavedKeyPref];
        tf.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];

    UIAlertAction *btn = [UIAlertAction actionWithTitle:@"Xác Nhận Key"
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) {
        NSString *k = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
        if (k.length == 0) {
            ShowKeyDialog(@"Vui lòng không để trống Key!");
        } else {
            VerifyKeyWithServer(k);
        }
    }];

    [alert addAction:btn];
    [vc presentViewController:alert animated:YES completion:nil];
}

__attribute__((constructor))
static void HeuKeyInit(void) {
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidFinishLaunchingNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *note) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            NSString *saved = [[NSUserDefaults standardUserDefaults] stringForKey:kSavedKeyPref];
            if (saved.length > 0) {
                VerifyKeyWithServer(saved);
            } else {
                ShowKeyDialog(nil);
            }
        });
    }];
}
