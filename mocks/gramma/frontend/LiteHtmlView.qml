import QtQuick
import Gramma.Html
import "mail-store.js" as MailStore
import Tacit.Kit as K

Item {
    id: view

    readonly property var slot: parent
    property var documentData: slot?.documentData ?? ({})
    readonly property Item scrollViewport: slot?.owner?.scrollViewport ?? null
    property string html: documentData.html ?? ""
    property string searchTerm: documentData.searchTerm ?? ""
    readonly property int searchMatchCount: document.searchMatchCount
    readonly property var t: K.Kit.tokens
    readonly property color quoteRuleColor: Qt.alpha(t.inkMain, t.wash.current + 0.04)
    property string backgroundMode: documentData.background ?? "none"
    readonly property string appliedBackground: document.fallbackBackground(html, backgroundMode, t.inkMain, t.overlay)
    readonly property real fallbackPadding: appliedBackground === "none" ? 0 : t.space.s
    readonly property bool ready: document.layoutRevision > 0
    readonly property bool loading: !ready || document.loadingOriginImages
    readonly property bool displayReady: ready && !document.loadingOriginImages
    readonly property bool imagePromptReady: ready
    readonly property bool hasExternalImages: document.hasMissingImages
    readonly property int imageCount: document.originImageCount
    readonly property int finishedImages: document.finishedOriginImages
    readonly property real progress: imageCount > 0 ? finishedImages / imageCount : (ready ? 1 : 0)
    readonly property real quotedHistoryToggleY: document.quoteToggleY
    readonly property bool quotedHistoryAnimating: quoteResize.running
    property bool quotedHistoryExpanded: documentData.historyExpanded ?? false
    Behavior on implicitHeight {
        enabled: view.ready && view.quotedHistoryToggleY > 0 && !K.Kit.reducedMotion
        NumberAnimation {
            id: quoteResize
            duration: K.Kit.ms(K.Kit.tokens.motion.arriveSmall.ms)
            easing.type: Easing.OutCubic
        }
    }
    implicitHeight: document.documentHeight

    function scrollHorizontally(delta) {
        if (Number.isFinite(delta))
            horizontal.contentX = Math.max(0, Math.min(horizontal.contentWidth - horizontal.width,
                horizontal.contentX + delta));
    }

    Connections {
        target: view.documentData.client ?? null
        ignoreUnknownSignals: true
        function onImagePoliciesChanged() { document.retryImages(); }
        function onMessageImagesAllowed(id, ok) {
            if (ok && id === document.messageId)
                document.retryImages();
        }
    }

    Flickable {
        id: horizontal
        objectName: "htmlHorizontalViewport"
        anchors.fill: parent
        contentWidth: document.width
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentWidth > width
        clip: true

        LiteHtmlItem {
            id: document
            objectName: view.visible ? "liteHtmlDocument" : ""
            width: Math.max(horizontal.width, documentWidth)
            height: documentHeight
            layoutWidth: Math.floor(horizontal.width)
            viewport: {
                let offset = 0;
                for (let item = view; item && item !== view.scrollViewport; item = item.parent)
                    offset += item.y;
                return Qt.rect(horizontal.contentX, view.scrollViewport ? -offset : 0,
                    horizontal.width, view.scrollViewport?.height ?? Math.min(720, height));
            }
            searchTerm: view.searchTerm
            messageId: view.documentData.messageId ?? ""
            daemonImages: !!view.documentData.client
            inlineSources: {
                const sources = Object.create(null);
                for (const file of view.documentData.attachments ?? [])
                    if (file.inline && file.inlineSource)
                        sources[file.id] = file.inlineSource;
                for (const image of view.documentData.sources ?? [])
                    sources[image.url] = image.source;
                return sources;
            }

            smartInkGround: view.documentData.smartInk
                ? view.t.windowGround : "transparent"
            smartDefaultInk: view.t.inkMeta
            smartInk: view.t.inkMain

            html: {
                const background = view.appliedBackground === "primary" ? view.t.inkMain
                    : view.appliedBackground === "overlay" ? view.t.overlay : "transparent";
                const rule = view.quoteRuleColor;
                const rgba = "rgba(" + Math.round(rule.r * 255) + "," + Math.round(rule.g * 255)
                    + "," + Math.round(rule.b * 255) + "," + rule.a + ")";
                const style = "<style>body{margin:0;color:" + (view.documentData.smartInk ? document.smartDefaultColor : view.t.inkMain)
                    + ";background:" + background + ";padding:" + view.fallbackPadding + "px;font:" + view.t.size.body + "px sans-serif}"
                    + "img{max-width:100%}a{color:" + view.t.accent + "}"
                    + "[data-tacit-quoted-history]{display:" + (view.quotedHistoryExpanded ? "block" : "none")
                    + " !important;padding-left:" + (view.documentData.quoteInset ?? view.t.space.m) + "px"
                    + "}[data-tacit-quoted-history] blockquote{margin-left:0;padding-left:" + view.t.space.m
                    + "px;border-left:1px solid " + rgba + "}"
                    + "[data-tacit-quoted-history]>blockquote{margin-left:0 !important;padding-left:0;border-left:0}</style>";
                const withQuoteToggle = view.html.replace(/<div data-tacit-quoted-history(?:="")? hidden>/,
                    '<div id="gramma-quote-toggle-slot" style="height:' + (view.t.height.action + view.t.space.m)
                    + 'px"></div><div data-tacit-quoted-history="">');
                return MailStore.withReaderStyles(withQuoteToggle, style);
            }
            onLinkRequested: link => Qt.openUrlExternally(link)
            Keys.onPressed: event => {
                if (event.matches(StandardKey.Copy)) {
                    document.copySelection();
                    event.accepted = true;
                }
            }
        }
    }
}
