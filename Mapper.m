#import <UIKit/UIKit.h>
#import <math.h>
#import <GameController/GameController.h>
@interface Mapper : NSObject
@property (nonatomic, weak) UIWindow *window;
@property (nonatomic, strong) NSMutableDictionary *profiles;
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UILabel *status;
@property (nonatomic, strong) UIButton *toggle;
@property (nonatomic, strong) UISegmentedControl *type;
@property (nonatomic, strong) NSMutableDictionary *points;
@property (nonatomic, strong) NSMutableArray *markers;
@property (nonatomic,strong) NSMutableDictionary<NSNumber *,UIControl *> *activeControls;
@property (nonatomic,strong) NSMutableSet<NSNumber *> *heldButtons;
@property BOOL editing;
@property BOOL markersVisible;
@property (nonatomic, strong) UISlider *sensitivity;
@property (nonatomic, strong) UISlider *deadzone;
@end
@implementation Mapper
-(UIButton*)button:(NSString*)title frame:(CGRect)frame action:(SEL)action parent:(UIView*)parent { UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem]; b.frame=frame; [b setTitle:title forState:UIControlStateNormal]; b.backgroundColor=[UIColor colorWithRed:.12 green:.23 blue:.38 alpha:1]; [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal]; b.layer.cornerRadius=8; [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside]; [parent addSubview:b]; return b; }
-(void)start { if(self.panel)return; UIWindow *w=nil; for(UIScene *s in UIApplication.sharedApplication.connectedScenes) if([s isKindOfClass:UIWindowScene.class]) for(UIWindow *candidate in ((UIWindowScene*)s).windows) if(candidate.isKeyWindow)w=candidate; if(!w){ [self performSelector:@selector(start) withObject:nil afterDelay:1]; return; } self.window=w; self.points=[[[NSUserDefaults standardUserDefaults] dictionaryForKey:@"UCM.points"] mutableCopy] ?: [NSMutableDictionary new]; self.markers=[NSMutableArray new]; self.toggle=[self button:@"Ã°ÂÂÂ®" frame:CGRectMake(15,55,48,40) action:@selector(open) parent:w]; [self.toggle addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(drag:)]]; self.panel=[[UIView alloc]initWithFrame:CGRectMake(70,45,270,399)]; self.panel.backgroundColor=[UIColor colorWithWhite:.08 alpha:.97]; self.panel.layer.cornerRadius=12; self.panel.layer.borderWidth=1; self.panel.layer.borderColor=UIColor.systemBlueColor.CGColor; [w addSubview:self.panel]; UILabel *handle=[[UILabel alloc] initWithFrame:CGRectMake(10,0,250,24)]; handle.text=@"Controller Mapper  â¢  Drag here"; handle.textAlignment=NSTextAlignmentCenter; handle.font=[UIFont boldSystemFontOfSize:12]; handle.textColor=UIColor.whiteColor; handle.userInteractionEnabled=YES; [handle addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragPanel:)]]; [self.panel addSubview:handle]; self.type=[[UISegmentedControl alloc]initWithItems:@[@"Xbox",@"PlayStation"]]; self.type.frame=CGRectMake(10,34,250,32); self.type.selectedSegmentIndex=[[NSUserDefaults standardUserDefaults] integerForKey:@"UCM.type"]; [self.type addTarget:self action:@selector(change) forControlEvents:UIControlEventValueChanged]; [self.panel addSubview:self.type]; self.status=[[UILabel alloc]initWithFrame:CGRectMake(10,72,250,45)]; self.status.textColor=UIColor.whiteColor; self.status.numberOfLines=2; self.status.font=[UIFont systemFontOfSize:12]; [self.panel addSubview:self.status]; [self button:@"Edit layout" frame:CGRectMake(10,124,120,35) action:@selector(edit) parent:self.panel]; [self button:@"Save / Play" frame:CGRectMake(140,124,120,35) action:@selector(save) parent:self.panel]; NSArray *labels=@[@"Sensitivity",@"Deadzone"]; for(int i=0;i<2;i++){ UILabel *l=[[UILabel alloc]initWithFrame:CGRectMake(10,169+i*35,85,30)]; l.text=labels[i]; l.textColor=UIColor.whiteColor; l.font=[UIFont systemFontOfSize:12]; [self.panel addSubview:l]; UISlider *s=[[UISlider alloc]initWithFrame:CGRectMake(100,169+i*35,155,30)]; s.minimumValue=0; s.maximumValue=1; s.value=i?.15:.5; [self.panel addSubview:s]; if(i)self.deadzone=s;else self.sensitivity=s; } [self button:@"Close" frame:CGRectMake(10,359,250,30) action:@selector(open) parent:self.panel]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(connectionChanged:) name:GCControllerDidConnectNotification object:nil]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(connectionChanged:) name:GCControllerDidDisconnectNotification object:nil]; [self button:@"Add / remove buttons" frame:CGRectMake(10,279,250,30) action:@selector(selectButtons) parent:self.panel]; [self button:@"Show / hide markers" frame:CGRectMake(10,319,250,30) action:@selector(toggleMarkers) parent:self.panel]; [self button:@"Saved layouts" frame:CGRectMake(10,239,250,30) action:@selector(layouts) parent:self.panel]; self.profiles=[[[NSUserDefaults standardUserDefaults] dictionaryForKey:@"UCM.profiles"] mutableCopy] ?: [NSMutableDictionary new]; [self restoreSettings]; [self restorePanelPosition]; [NSTimer scheduledTimerWithTimeInterval:.1 target:self selector:@selector(tick:) userInfo:nil repeats:YES]; [self refresh]; self.activeControls=[NSMutableDictionary new]; self.heldButtons=[NSMutableSet new]; [NSTimer scheduledTimerWithTimeInterval:1.0/60.0 target:self selector:@selector(processInput:) userInfo:nil repeats:YES]; if(![[NSUserDefaults standardUserDefaults] boolForKey:@"UCM.chosen"]) [self choose]; }
-(void)tick:(NSTimer*)timer { if(!self.panel.hidden){ [self clampPanel]; [self refresh]; } }
// Public UIKit control dispatch; custom game surfaces need a cooperating adapter.
-(void)emitInput:(NSUInteger)i phase:(NSString *)phase point:(CGPoint)p axis:(CGPoint)axis {
    [NSNotificationCenter.defaultCenter postNotificationName:@"UCMMappedInput" object:self userInfo:@{@"button":@(i),@"phase":phase,@"x":@(p.x),@"y":@(p.y),@"axisX":@(axis.x),@"axisY":@(axis.y)}];
}
-(void)processInput:(NSTimer *)timer {
    GCExtendedGamepad *g=GCController.controllers.firstObject.extendedGamepad;
    BOOL enabled=g && self.panel.hidden && !self.editing && UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
    NSArray *inputs=g?@[g.buttonA,g.buttonB,g.buttonX,g.buttonY,g.leftShoulder,g.rightShoulder,g.leftTrigger,g.rightTrigger,NSNull.null,NSNull.null,g.leftThumbstickButton ?: (id)NSNull.null,g.rightThumbstickButton ?: (id)NSNull.null,g.dpad.up,g.dpad.down,g.dpad.left,g.dpad.right]:@[];
    for(NSUInteger i=0;i<16;i++){
        NSNumber *idx=@(i); NSString *key=[NSString stringWithFormat:@"%ld.%lu",(long)self.type.selectedSegmentIndex,(unsigned long)i]; NSArray *p=self.points[key];
        CGPoint pt=p.count==2?CGPointMake([p[0] doubleValue]*self.window.bounds.size.width,[p[1] doubleValue]*self.window.bounds.size.height):CGPointZero;
        CGPoint axis=CGPointZero; BOOL down=NO;
        if(enabled && p.count==2){
            if(i==8 || i==9){ GCControllerDirectionPad *stick=i==8?g.leftThumbstick:g.rightThumbstick; axis=CGPointMake(stick.xAxis.value,-stick.yAxis.value); down=hypot(axis.x,axis.y)>self.deadzone.value; axis.x*=self.sensitivity.value*2; axis.y*=self.sensitivity.value*2; }
            else if(inputs[i]!=NSNull.null) down=[(GCControllerButtonInput *)inputs[i] isPressed];
        }
        BOOL was=[self.heldButtons containsObject:idx];
        if(down && !was){
            [self.heldButtons addObject:idx];
            if(i!=8 && i!=9){ UIView *v=[self.window hitTest:pt withEvent:nil]; while(v && ![v isKindOfClass:UIControl.class])v=v.superview; if(v && v!=self.toggle && ![v isDescendantOfView:self.panel]){ UIControl *c=(UIControl *)v; if(c.enabled){self.activeControls[idx]=c; [c sendActionsForControlEvents:UIControlEventTouchDown];}} }
            [self emitInput:i phase:@"began" point:pt axis:axis];
        } else if(down && (i==8 || i==9)) [self emitInput:i phase:@"changed" point:pt axis:axis];
        else if(!down && was){
            [self.heldButtons removeObject:idx]; UIControl *c=self.activeControls[idx]; [self.activeControls removeObjectForKey:idx]; [c sendActionsForControlEvents:enabled && p.count==2?UIControlEventTouchUpInside:UIControlEventTouchCancel];
            [self emitInput:i phase:enabled?@"ended":@"cancelled" point:pt axis:CGPointZero];
        }
    }
}
-(void)connectionChanged:(NSNotification*)note { [self refresh]; }
-(void)refresh { if(!self.status)return; GCController *c=GCController.controllers.firstObject; GCExtendedGamepad *g=c.extendedGamepad; if(!c){self.status.text=@"Pair controller in iOS Bluetooth settings";return;} if(!g){self.status.text=@"Connected: extended gamepad unavailable";return;} NSMutableArray *pressed=[NSMutableArray new]; NSArray *buttons=@[g.buttonA,g.buttonB,g.buttonX,g.buttonY,g.leftShoulder,g.rightShoulder,g.leftTrigger,g.rightTrigger,g.dpad.up,g.dpad.down,g.dpad.left,g.dpad.right]; NSArray *names=self.type.selectedSegmentIndex?@[@"Cross",@"Circle",@"Square",@"Triangle",@"L1",@"R1",@"L2",@"R2",@"Up",@"Down",@"Left",@"Right"]:@[@"A",@"B",@"X",@"Y",@"LB",@"RB",@"LT",@"RT",@"Up",@"Down",@"Left",@"Right"]; for(NSUInteger i=0;i<buttons.count;i++)if(((GCControllerButtonInput*)buttons[i]).pressed)[pressed addObject:names[i]]; self.status.text=[NSString stringWithFormat:@"%@ Ã¢ÂÂ¢ %@\nLS %.2f %.2f | RS %.2f %.2f",c.vendorName ?: @"Connected",[pressed componentsJoinedByString:@" "],g.leftThumbstick.xAxis.value,g.leftThumbstick.yAxis.value,g.rightThumbstick.xAxis.value,g.rightThumbstick.yAxis.value]; }
-(void)open { self.panel.hidden=!self.panel.hidden; if(!self.panel.hidden){ [self clampPanel]; [self.window bringSubviewToFront:self.panel]; [self.window bringSubviewToFront:self.toggle]; } }
-(void)clampPanel {
    CGRect area=UIEdgeInsetsInsetRect(self.window.bounds,self.window.safeAreaInsets);
    CGRect f=self.panel.frame;
    // On short landscape screens, keep the title reachable and allow dragging to lower controls.
    CGFloat minX=CGRectGetMinX(area), maxX=CGRectGetMaxX(area)-f.size.width;
    CGFloat minY=CGRectGetMinY(area), maxY=CGRectGetMaxY(area)-f.size.height;
    f.origin.x=MAX(MIN(minX,maxX),MIN(MAX(minX,maxX),f.origin.x));
    f.origin.y=MAX(MIN(minY,maxY),MIN(MAX(minY,maxY),f.origin.y));
    self.panel.frame=f;
}
-(void)restorePanelPosition {
    NSArray *p=[[NSUserDefaults standardUserDefaults] arrayForKey:@"UCM.panelPosition"];
    if(p.count==2) self.panel.center=CGPointMake([p[0] doubleValue]*self.window.bounds.size.width,[p[1] doubleValue]*self.window.bounds.size.height);
    [self clampPanel];
}
-(void)dragPanel:(UIPanGestureRecognizer*)g {
    CGPoint d=[g translationInView:self.window];
    self.panel.center=CGPointMake(self.panel.center.x+d.x,self.panel.center.y+d.y);
    [self clampPanel];
    [g setTranslation:CGPointZero inView:self.window];
    if(g.state==UIGestureRecognizerStateEnded || g.state==UIGestureRecognizerStateCancelled){
        CGSize size=self.window.bounds.size;
        if(size.width>0 && size.height>0) [[NSUserDefaults standardUserDefaults] setObject:@[@(self.panel.center.x/size.width),@(self.panel.center.y/size.height)] forKey:@"UCM.panelPosition"];
    }
}
-(void)drag:(UIPanGestureRecognizer*)g { UIView *v=g.view; CGPoint d=[g translationInView:self.window]; CGFloat x=MAX(v.bounds.size.width/2,MIN(self.window.bounds.size.width-v.bounds.size.width/2,v.center.x+d.x)); CGFloat y=MAX(v.bounds.size.height/2,MIN(self.window.bounds.size.height-v.bounds.size.height/2,v.center.y+d.y)); v.center=CGPointMake(x,y); [g setTranslation:CGPointZero inView:self.window]; }
-(void)change { if(self.editing)[self save]; [[NSUserDefaults standardUserDefaults] setInteger:self.type.selectedSegmentIndex forKey:@"UCM.type"];  }
-(NSArray*)buttonNames { return self.type.selectedSegmentIndex?@[@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ¡",@"Ã¢ÂÂ³",@"L1",@"R1",@"L2",@"R2",@"LS",@"RS",@"L3",@"R3",@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ"]:@[@"A",@"B",@"X",@"Y",@"LB",@"RB",@"LT",@"RT",@"LS",@"RS",@"L3",@"R3",@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ"]; }
-(void)capture { if(!self.editing)return; for(UIView *v in self.markers) self.points[v.accessibilityIdentifier]=@[@(v.center.x/self.window.bounds.size.width),@(v.center.y/self.window.bounds.size.height)]; }
-(void)selectButtons { [self capture]; UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Choose mapping buttons" message:@"Tap a button to add or remove it. Repeat to select more." preferredStyle:UIAlertControllerStyleAlert]; NSArray *names=[self buttonNames]; for(NSUInteger i=0;i<names.count;i++){ NSString *key=[NSString stringWithFormat:@"%ld.%lu",(long)self.type.selectedSegmentIndex,(unsigned long)i]; BOOL exists=self.points[key]!=nil; [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@ %@",exists?@"Remove":@"Add",names[i]] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ for(UIView *v in self.markers)[v removeFromSuperview]; [self.markers removeAllObjects]; if(exists)[self.points removeObjectForKey:key]; else self.points[key]=@[@(.12+.24*(i%4)),@(.45+.12*(i/4))]; [[NSUserDefaults standardUserDefaults] setObject:self.points forKey:@"UCM.points"]; [self edit]; }]]; } [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self present:a]; }
-(void)toggleMarkers { if(self.markersVisible){ [self save]; self.markersVisible=NO; } else { [self edit]; } }
-(void)edit { [self capture]; self.editing=YES; self.markersVisible=YES; for(UIView *v in self.markers)[v removeFromSuperview]; [self.markers removeAllObjects]; NSArray *names=self.type.selectedSegmentIndex?@[@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ¡",@"Ã¢ÂÂ³",@"L1",@"R1",@"L2",@"R2",@"LS",@"RS",@"L3",@"R3",@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ"]:@[@"A",@"B",@"X",@"Y",@"LB",@"RB",@"LT",@"RT",@"LS",@"RS",@"L3",@"R3",@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ",@"Ã¢ÂÂ"]; for(NSUInteger i=0;i<names.count;i++){ NSString *key=[NSString stringWithFormat:@"%ld.%lu",(long)self.type.selectedSegmentIndex,(unsigned long)i]; if(!self.points[key])continue; UILabel *v=[[UILabel alloc]initWithFrame:CGRectMake(0,0,38,38)]; v.text=names[i]; v.accessibilityIdentifier=key; v.textAlignment=NSTextAlignmentCenter; v.textColor=UIColor.whiteColor; v.backgroundColor=[UIColor.systemBlueColor colorWithAlphaComponent:.75]; v.layer.cornerRadius=19; v.clipsToBounds=YES; v.userInteractionEnabled=YES; NSArray *p=self.points[key]; v.center=CGPointMake((p?[p[0] doubleValue]:.12+.24*(i%4))*self.window.bounds.size.width,(p?[p[1] doubleValue]:.45+.12*(i/4))*self.window.bounds.size.height); [v addGestureRecognizer:[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(drag:)]]; [self.window addSubview:v]; [self.markers addObject:v]; } self.panel.hidden=YES; [self.window bringSubviewToFront:self.toggle]; }
-(void)save { for(UIView *v in self.markers){ self.points[v.accessibilityIdentifier]=@[@(v.center.x/self.window.bounds.size.width),@(v.center.y/self.window.bounds.size.height)]; [v removeFromSuperview]; } [self.markers removeAllObjects]; self.editing=NO; self.markersVisible=NO; [[NSUserDefaults standardUserDefaults] setObject:self.points forKey:@"UCM.points"]; [self persistSettings]; self.panel.hidden=YES; }
-(NSString*)game { NSBundle *b=NSBundle.mainBundle; return [b objectForInfoDictionaryKey:@"CFBundleDisplayName"] ?: [b objectForInfoDictionaryKey:@"CFBundleName"] ?: b.bundleIdentifier ?: @"Unknown game"; }
-(void)persistSettings { NSUserDefaults *d=NSUserDefaults.standardUserDefaults; [d setFloat:self.sensitivity.value forKey:@"UCM.sensitivity"]; [d setFloat:self.deadzone.value forKey:@"UCM.deadzone"]; }
-(void)restoreSettings { NSUserDefaults *d=NSUserDefaults.standardUserDefaults; if([d objectForKey:@"UCM.sensitivity"])self.sensitivity.value=[d floatForKey:@"UCM.sensitivity"]; if([d objectForKey:@"UCM.deadzone"])self.deadzone.value=[d floatForKey:@"UCM.deadzone"]; }
-(void)present:(UIAlertController*)a { UIViewController *vc=self.window.rootViewController; while(vc.presentedViewController)vc=vc.presentedViewController; [vc presentViewController:a animated:YES completion:nil]; }
-(void)choose { UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Choose your controller" message:@"Select Xbox or PlayStation. Pair in iOS Bluetooth settings." preferredStyle:UIAlertControllerStyleAlert]; for(NSInteger i=0;i<2;i++){ [a addAction:[UIAlertAction actionWithTitle:i?@"PlayStation":@"Xbox" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){self.type.selectedSegmentIndex=i; [self change]; [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"UCM.chosen"]; }]]; } [self present:a]; }
-(void)layouts { UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Saved layouts" message:[self game] preferredStyle:UIAlertControllerStyleAlert]; [a addAction:[UIAlertAction actionWithTitle:@"Save new layout" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self nameLayout];}]]; for(NSString *key in [self.profiles.allKeys sortedArrayUsingSelector:@selector(compare:)]){ NSDictionary *p=self.profiles[key]; [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@ Ã¢ÂÂ¢ %@",p[@"name"],[p[@"type"] integerValue]?@"PS":@"Xbox"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self loadLayout:key];}]]; } [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self present:a]; }
-(void)nameLayout { if(self.editing)[self save]; UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Save layout" message:[self game] preferredStyle:UIAlertControllerStyleAlert]; [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"Layout name";}]; [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *name=[a.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if(!name.length)return; self.profiles[NSUUID.UUID.UUIDString]=@{@"name":name,@"game":[self game],@"bundle":NSBundle.mainBundle.bundleIdentifier ?: @"",@"type":@(self.type.selectedSegmentIndex),@"points":[self.points copy],@"sensitivity":@(self.sensitivity.value),@"deadzone":@(self.deadzone.value)}; [NSUserDefaults.standardUserDefaults setObject:self.profiles forKey:@"UCM.profiles"]; [self persistSettings];}]]; [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self present:a]; }
-(void)loadLayout:(NSString*)key { NSDictionary *p=self.profiles[key]; if(self.editing)[self save]; self.points=[p[@"points"] mutableCopy]; self.type.selectedSegmentIndex=[p[@"type"] integerValue]; self.sensitivity.value=[p[@"sensitivity"] floatValue]; self.deadzone.value=[p[@"deadzone"] floatValue]; [self change]; [self save]; }

@end
static Mapper *mapper;
__attribute__((constructor)) static void initMapper(void){ dispatch_async(dispatch_get_main_queue(),^{ mapper=[Mapper new]; [mapper performSelector:@selector(start) withObject:nil afterDelay:2]; }); }
