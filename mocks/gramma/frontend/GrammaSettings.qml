import QtQuick
import "mail-labels.js" as Labels
import QtQuick.Layouts
import Tacit.Kit as K
import "mail-providers.js" as Providers

Item {
    id:settings
    required property var controller
    signal googleReconnectRequested()
    signal googleReconnectCanceled()
    property bool googleReconnectPending: false
    property string googleReconnectError: ""
    onVisibleChanged: if (!visible && googleReconnectPending) googleReconnectCanceled()
    readonly property var t:K.Kit.tokens
    readonly property real pageInset:width<t.width.list?t.space.xl:t.space.page
    readonly property bool twoColumns:width-pageInset*2>=t.width.panel*2+t.space.page
    readonly property real columnWidth:Math.min(t.width.rail*2,(width-pageInset*2-(twoColumns?t.space.page:0))/(twoColumns?2:1))
    property string editingSignature:""
    property string removalEmail:""
    property string disconnectAccountId: ""
    property string folderSettingsId: ""
    property string reconnectAccountId: ""
    readonly property var passwordReconnectAccounts: controller.accounts.filter(account => {
        const sync = controller.syncStatusByAccount?.[account.id];
        return account.provider === "managed-imap" && account.categoryProvider !== "gmail"
            && !!sync?.failed && !sync.googleSignInAgain;
    })
    readonly property var reconnectAccount: passwordReconnectAccounts.find(account => account.id === reconnectAccountId) ?? null
    readonly property var disconnectAccount: controller.accounts.find(a => a.id === disconnectAccountId) ?? null
    component Rule:Rectangle {height:1;color:Qt.alpha(settings.t.inkMain,settings.t.wash.hover+0.02)}
    component Heading:Item {
        property string text
        property bool agent:false
        width:settings.columnWidth;height:settings.t.height.row
        Rectangle {visible:parent.agent;x:0;y:parent.height/2;width:settings.t.space.s;height:1;color:settings.controller.agentInk}
        K.TacitText {x:parent.agent?settings.t.space.l:0;anchors.verticalCenter:parent.verticalCenter;text:parent.text;size:"body";weight:"strong";color:parent.agent?settings.controller.agentInk:settings.t.inkMain}
    }
    component Setting:K.WordAction {
        id:row
        property string label
        property string value
        property string note:""
        property bool quiet:false
        property var options:[]
        signal picked(int index)
        width:settings.columnWidth;height:rowContent.implicitHeight+settings.t.space.l*2
        readonly property string displayValue: options.length ? Labels.display(value) : value
        text:"";Accessible.name:label+", "+displayValue
        onActivated:if(options.length)menu.openAt(row,row.width-menu.implicitWidth,row.height)
        ColumnLayout {
            id:rowContent
            anchors.left:parent.left;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
            spacing:settings.t.space.s
            RowLayout {Layout.fillWidth:true;spacing:settings.t.space.l
                K.TacitText {Layout.fillWidth:true;Layout.minimumWidth:0;wrapMode:Text.Wrap;text:row.label;ink:"sec"}
                K.TacitText {Layout.maximumWidth:row.width*0.45;wrapMode:Text.Wrap;text:row.displayValue;weight:"medium";ink:row.quiet?"meta":"main"}
                K.Symbol {visible:row.options.length>0;text:"expand_more";size:settings.t.icon.rail;color:settings.t.inkMeta}
            }
            K.TacitText {visible:row.note!=="";Layout.fillWidth:true;wrapMode:Text.Wrap;text:row.note;size:"meta";ink:"meta"}
        }
        Rule {anchors.bottom:parent.bottom;width:parent.width}
        GrammaMenu {id:menu;items:row.options.map(v=>({label:Labels.display(v),checked:v===row.value}));onPicked:i=>row.picked(i)}
    }
    Flickable {
        id:view;objectName:"settingsScroll"
        anchors.fill:parent;contentWidth:width;contentHeight:settingsContent.y+settingsContent.implicitHeight+settings.t.space.page;clip:true;boundsBehavior:Flickable.StopAtBounds
        ColumnLayout {
            id:settingsContent
            x:(parent.width-width)/2;y:settings.t.space.page
            width:Math.max(0,Math.min(parent.width-settings.pageInset*2,settings.twoColumns?settings.t.width.rail*4+settings.t.space.page:settings.t.width.rail*2));spacing:settings.t.space.l
            GrammaAction {
                text: settings.controller.signedInAccountCount ? qsTr("Back to Mail") : qsTr("Back to provider selection")
                onActivated: settings.controller.act(settings.controller.signedInAccountCount ? "back" : "setup")
            }
            Rule {Layout.fillWidth:true}
            Headline {text:qsTr("Settings")}
            GridLayout {
                id:columns;objectName:"settingsColumns"
                Layout.fillWidth:true;Layout.topMargin:settings.t.space.l
                columns:settings.twoColumns?2:1;columnSpacing:settings.t.space.page;rowSpacing:settings.t.space.page
            Column {
                Layout.fillWidth:true;Layout.alignment:Qt.AlignTop;Layout.preferredWidth:settings.columnWidth;spacing:0
                Heading {text:qsTr("Accounts")}
                Repeater {
                    model: settings.controller.accounts
                    delegate: Setting {
                        required property var modelData
                        readonly property string provider: modelData.provider
                        readonly property bool canDisconnect: ["managed-imap", "managed-jmap", "offline-imap", "stopping-imap", "removing-imap"].includes(provider)
                        label: modelData.name === modelData.email ? modelData.email : modelData.name + ", " + modelData.email
                        value: provider === "offline-imap" ? qsTr("Disconnected · local copy kept") :
                            provider === "stopping-imap" || provider === "removing-imap" ? qsTr("Cleanup incomplete") :
                            (settings.controller.syncStatusByAccount?.[modelData.id]?.googleSignInAgain
                                || settings.controller.syncStatusByAccount?.[modelData.id]?.fastmailSignInAgain)
                            ? qsTr("Sign in again") : qsTr("Signed in")
                        quiet: true
                        note: canDisconnect ? (provider === "offline-imap" || provider === "removing-imap"
                            ? qsTr("Remove local mail") : qsTr("Disconnect")) : ""
                        onActivated: if (canDisconnect) settings.disconnectAccountId = modelData.id
                    }
                }
                GrammaAction {
                    objectName: "googleSignInAgain"
                    visible: !!settings.controller.mailboxClient && settings.controller.accounts.some(account =>
                        (account.provider === "offline-imap"
                            && (account.categoryProvider === "gmail"
                                || Providers.settings("", account.email) === Providers.settings("Gmail", "")))
                        || (account.provider === "managed-imap"
                            && settings.controller.syncStatusByAccount?.[account.id]?.googleSignInAgain))
                    enabled: !settings.googleReconnectPending
                    text: qsTr("Sign in to Google again")
                    onActivated: settings.googleReconnectRequested()
                }
                K.TacitText {
                    width: parent.width
                    visible: settings.googleReconnectPending || !!settings.googleReconnectError
                    wrapMode: Text.Wrap
                    text: settings.googleReconnectPending
                        ? qsTr("Finish signing in to Google in your browser.") : settings.googleReconnectError
                }
                GrammaAction {
                    objectName: "cancelGoogleReconnect"
                    visible: settings.googleReconnectPending
                    text: qsTr("Cancel sign-in")
                    onActivated: settings.googleReconnectCanceled()
                }
                GrammaAction {
                    visible: settings.controller.accounts.some(account =>
                        settings.controller.syncStatusByAccount?.[account.id]?.fastmailSignInAgain)
                    text: qsTr("Sign in to Fastmail again")
                    onActivated: settings.controller.act("setup")
                }
                Loader {
                    width: parent.width
                    active: !!settings.disconnectAccountId && !!settings.disconnectAccount
                    sourceComponent: DisconnectPrompt {
                        client: settings.controller.mailboxClient
                        account: settings.disconnectAccount
                        onClosed: settings.disconnectAccountId = ""
                        onRemovalStarted: accountId => settings.controller.startLocalMailRemoval(accountId)
                    }
                }
                Repeater {
                    model: settings.controller.accounts.filter(account => ["managed-imap", "imap-smtp"].includes(account.provider))
                    delegate: Setting {
                        required property var modelData
                        readonly property var sync: settings.controller.syncStatusByAccount?.[modelData.id]
                        readonly property bool missing: !!sync?.folders && ["Archive", "Spam", "Sent", "Trash"]
                            .some(role => !sync.folders[role])
                        label: qsTr("Folders for %1").arg(modelData.email)
                        value: sync?.failed ? qsTr("Sync interrupted") : missing ? qsTr("Check folders")
                            : sync?.lastSynced ? qsTr("Synced") : qsTr("Checking")
                        note: [sync?.lastSynced ? qsTr("Last synced %1").arg(new Date(sync.lastSynced).toLocaleString()) : "",
                               sync?.sentCopyPending ? qsTr("Mail sent. Copy in Sent pending.") : ""]
                              .filter(Boolean).join("\n")
                        onActivated: settings.folderSettingsId = modelData.id
                    }
                }
                Loader {
                    width: parent.width
                    active: !!settings.folderSettingsId
                    sourceComponent: AccountFolders {
                        client: settings.controller.mailboxClient
                        accountId: settings.folderSettingsId
                        onClosed: settings.folderSettingsId = ""
                    }
                }
                Item {width:1;height:settings.t.space.m}
                Repeater {
                    model: settings.passwordReconnectAccounts
                    delegate: GrammaAction {
                        required property var modelData
                        objectName: "passwordReconnect-" + modelData.id
                        text: qsTr("Reconnect %1").arg(modelData.email)
                        onActivated: settings.reconnectAccountId = modelData.id
                    }
                }
                Loader {
                    width: parent.width
                    active: !!settings.reconnectAccount
                    sourceComponent: ReconnectPrompt {
                        client: settings.controller.mailboxClient
                        account: settings.reconnectAccount
                        onClosed: settings.reconnectAccountId = ""
                    }
                }
                Row {spacing:settings.t.space.xl+settings.t.space.xs/2
                    GrammaAction {text:qsTr("Add account");onActivated:settings.controller.act("setup")}
                    GrammaAction {visible:!settings.controller.mailboxClient;text:qsTr("Remove an account");onActivated:removeMenu.openAt(this,0,height)}
                }
                GrammaAction {visible:settings.removalEmail!=="";text:qsTr("Remove %1").arg(settings.removalEmail);risk:true;confirm:qsTr("Remove %1 from this preview").arg(settings.removalEmail);onActivated:{settings.controller.act("removeAccount",{email:settings.removalEmail});settings.removalEmail="";}}
                Item {width:1;height:settings.t.height.action}
                Heading {text:qsTr("Your agent");agent:true}
                Setting {label:qsTr("Draft replies for you to review");value:settings.controller.settings.agentDrafts?"On":"Off";options:["On","Off"];onPicked:i=>settings.controller.act("setting",{key:"agentDrafts",value:i===0})}
                Setting {visible: !settings.controller.mailboxClient;label:qsTr("Sort new mail into mailboxes");value:settings.controller.settings.agentSort?"On":"Off";options:["On","Off"];onPicked:i=>settings.controller.act("setting",{key:"agentSort",value:i===0})}
                Setting {label:qsTr("Mail it may read");value:settings.controller.settings.agentScope;options:["Work only","Personal only","All accounts"];onPicked:i=>settings.controller.act("setting",{key:"agentScope",value:options[i]})}
                Setting {label:qsTr("Sending");value:qsTr("Never on its own");quiet:true;note:qsTr("Your agent can prepare mail. Only you send it.")}
            }
            Column {
                Layout.fillWidth:true;Layout.alignment:Qt.AlignTop;Layout.preferredWidth:settings.columnWidth;spacing:0
                Heading {text:qsTr("Sending")}
                Setting {label:qsTr("Undo after sending");value:qsTr("%1 seconds").arg(settings.controller.settings.undoSeconds);options:[5,10,20,30].map(n => qsTr("%1 seconds").arg(n));onPicked:i=>settings.controller.act("setting",{key:"undoSeconds",value:[5,10,20,30][i]})}
                Setting {label:qsTr("Signature for Work");value:settings.controller.settings.workSignature.replace(/\n/g,", ");onActivated:settings.editingSignature=settings.editingSignature==="workSignature"?"":"workSignature"}
                K.TextArea {visible:settings.editingSignature==="workSignature";width:parent.width;label:qsTr("Signature for Work");text:settings.controller.settings.workSignature;onEdited:{const value=text;Qt.callLater(function(){settings.controller.act("setting",{key:"workSignature",value:value});});}onDismissed:settings.editingSignature=""}
                Setting {label:qsTr("Signature for Personal");value:settings.controller.settings.personalSignature.replace(/\n/g,", ");onActivated:settings.editingSignature=settings.editingSignature==="personalSignature"?"":"personalSignature"}
                K.TextArea {visible:settings.editingSignature==="personalSignature";width:parent.width;label:qsTr("Signature for Personal");text:settings.controller.settings.personalSignature;onEdited:{const value=text;Qt.callLater(function(){settings.controller.act("setting",{key:"personalSignature",value:value});});}onDismissed:settings.editingSignature=""}
                Item {width:1;height:settings.t.height.action}
                Heading {text:qsTr("Reading")}
                Setting {
                    objectName: "textMailColourSetting"
                    readonly property var inks: ["main", "sec", "meta", "faint", "smart"]
                    label: qsTr("Font colour")
                    options: [qsTr("inkMain"), qsTr("inkSec"), qsTr("inkMeta"), qsTr("inkFaint"), qsTr("Smart")]
                    value: options[inks.indexOf(settings.controller.settings.bodyInk)]
                    onPicked: index => settings.controller.act("setting", {key: "bodyInk", value: inks[index]})
                }
                Setting {
                    objectName: "textMailWeightSetting"
                    readonly property var weights: [300, 350, 400, 450, 500, 550, 600]
                    label: qsTr("Mail text weight")
                    options: weights.map(value => String(value))
                    value: String(settings.controller.settings.bodyWeight)
                    onPicked: index => settings.controller.act("setting", {key: "bodyWeight", value: weights[index]})
                }
                Setting {
                    objectName: "htmlBackgroundSetting"
                    readonly property var modes: ["none", "primary", "overlay", "auto"]
                    label: qsTr("HTML mail background")
                    options: [qsTr("None"), qsTr("Primary ink"), qsTr("Overlay"), qsTr("Auto")]
                    value: options[modes.indexOf(settings.controller.settings.htmlBackground)]
                    onPicked: index => settings.controller.act("setting", {key: "htmlBackground", value: modes[index]})
                }
                Setting {label:qsTr("Pictures from the web");value:settings.controller.settings.pictures;note:qsTr("Pictures in mail can tell the sender when you opened it.");options:["Ask first","Never","Always"];onPicked:i=>settings.controller.act("setting",{key:"pictures",value:options[i]})}
                Item {width:1;height:settings.t.height.action}
                Heading {text:qsTr("Notifications")}
                Setting {label:qsTr("New mail");value:settings.controller.settings.notifications;options:["From people only","All new mail","Off"];onPicked:i=>settings.controller.act("setting",{key:"notifications",value:options[i]})}
                Item {width:1;height:settings.t.height.action}
                Heading {text:qsTr("Accessibility")}
                Item {width:parent.width;height:settings.t.height.row
                    K.TacitText {anchors.verticalCenter:parent.verticalCenter;text:qsTr("Reduce motion");ink:"sec"}
                    K.Switch {objectName:"reduceMotion";anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;label:qsTr("Reduce motion");checked:settings.controller.settings.reducedMotion;onToggled:v=>settings.controller.act("setting",{key:"reducedMotion",value:v})}
                }
            }
        }
    }
    }
    GrammaMenu {id:removeMenu;items:settings.controller.accounts.map(a=>({label:a.name+", "+a.email}));onPicked:i=>settings.removalEmail=settings.controller.accounts[i].email}
    K.Glide {view:view}
    K.ScrollBar {view:view;anchors.fill:view}
}
