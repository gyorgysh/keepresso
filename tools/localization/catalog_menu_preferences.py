from catalog_v121_core import CORE as V121_CORE

LANGUAGES = "hu es fr de zh-Hans it ja ko ru pt-BR tr pl uk zh-Hant".split()


def translations(*values):
    return dict(zip(LANGUAGES, values))


APP = {key: V121_CORE[key].copy() for key in ("Captive portal", "Wi-Fi radio", "DNS")}
APP.update({
    "Keeps the Mac awake on battery too. Turn this off before putting it in a bag.": translations(
        "Akkumulátorról is ébren tartja a Macet. Kapcsold ki, mielőtt táskába teszed.",
        "Mantiene el Mac activo incluso con batería. Desactívalo antes de guardarlo en una bolsa.",
        "Garde le Mac éveillé même sur batterie. Désactivez cette option avant de le ranger dans un sac.",
        "Hält den Mac auch im Akkubetrieb wach. Schalte dies aus, bevor du ihn in eine Tasche steckst.",
        "使用电池时也让 Mac 保持唤醒。将 Mac 放入包中前请关闭此功能。",
        "Mantiene il Mac attivo anche a batteria. Disattiva questa opzione prima di riporlo in una borsa.",
        "バッテリー駆動時も Mac をスリープさせません。バッグに入れる前にオフにしてください。",
        "배터리로 사용 중일 때도 Mac을 깨어 있게 합니다. 가방에 넣기 전에 끄세요.",
        "Поддерживает Mac в активном состоянии и при работе от аккумулятора. Отключите перед тем, как убрать его в сумку.",
        "Mantém o Mac ativo mesmo na bateria. Desative antes de colocá-lo na bolsa.",
        "Mac'i pilde de uyanık tutar. Çantaya koymadan önce bunu kapatın.",
        "Utrzymuje Maca w stanie aktywności także na baterii. Wyłącz tę opcję przed włożeniem go do torby.",
        "Утримує Mac активним також від акумулятора. Вимкніть цю опцію, перш ніж покласти його в сумку.",
        "使用電池時也讓 Mac 保持喚醒。將 Mac 放入包包前請關閉此功能。",
    ),
    "Install the administrator helper to use these controls without repeated password prompts.": translations(
        "Telepítsd a rendszergazdai segédet, hogy ne kelljen újra megadnod a jelszavad ezekhez a vezérlőkhöz.",
        "Instala el asistente de administrador para usar estos controles sin solicitudes de contraseña repetidas.",
        "Installez l’assistant administrateur pour utiliser ces commandes sans saisies répétées du mot de passe.",
        "Installiere den Administrator-Helfer, um diese Steuerelemente ohne wiederholte Passwortabfragen zu verwenden.",
        "安装管理员辅助程序，无需反复输入密码即可使用这些控件。",
        "Installa l’assistente amministratore per usare questi controlli senza ripetute richieste di password.",
        "管理者ヘルパーをインストールすると、パスワードを繰り返し求められずに操作できます。",
        "관리자 도우미를 설치하면 암호를 반복해서 입력하지 않고 이 제어 기능을 사용할 수 있습니다.",
        "Установите помощник администратора, чтобы пользоваться этими элементами управления без повторных запросов пароля.",
        "Instale o auxiliar de administrador para usar estes controles sem solicitações repetidas de senha.",
        "Bu denetimleri tekrar parola girmeden kullanmak için yönetici yardımcısını yükleyin.",
        "Zainstaluj pomocnika administratora, aby korzystać z tych elementów sterujących bez ponownych próśb o hasło.",
        "Установіть помічник адміністратора, щоб користуватися цими елементами керування без повторних запитів пароля.",
        "安裝管理員輔助程式，無須重複輸入密碼即可使用這些控制項。",
    ),
    "Dismiss helper tip": translations(
        "Segédtelepítési tipp bezárása", "Descartar el consejo del asistente", "Masquer le conseil sur l’assistant",
        "Helferhinweis ausblenden", "关闭辅助程序提示", "Ignora il suggerimento sull’assistente",
        "ヘルパーのヒントを閉じる", "도우미 팁 닫기", "Скрыть подсказку о помощнике", "Dispensar dica do auxiliar",
        "Yardımcı ipucunu kapat", "Ukryj wskazówkę o pomocniku", "Приховати підказку про помічник", "關閉輔助程式提示",
    ),
    "Show AWDL, game priority, and controller controls in the menu.": translations(
        "Az AWDL, a játékprioritás és a kontroller beállításainak megjelenítése a menüben.",
        "Muestra en el menú los controles de AWDL, prioridad de juegos y mando.",
        "Affiche les commandes AWDL, de priorité des jeux et de manette dans le menu.",
        "Zeigt Steuerelemente für AWDL, Spielpriorität und Controller im Menü.",
        "在菜单中显示 AWDL、游戏优先级和手柄控制项。",
        "Mostra nel menu i controlli per AWDL, priorità di gioco e controller.",
        "AWDL、ゲームの優先度、コントローラの設定をメニューに表示します。",
        "메뉴에 AWDL, 게임 우선순위, 컨트롤러 설정을 표시합니다.",
        "Показывает в меню настройки AWDL, приоритета игр и контроллера.",
        "Mostra no menu os controles de AWDL, prioridade dos jogos e controle.",
        "AWDL, oyun önceliği ve oyun kumandası denetimlerini menüde gösterir.",
        "Pokazuje w menu ustawienia AWDL, priorytetu gier i kontrolera.",
        "Показує в меню налаштування AWDL, пріоритету ігор і контролера.",
        "在選單中顯示 AWDL、遊戲優先順序和控制器設定。",
    ),
    "Open a network login page or troubleshoot your connection.": translations(
        "Nyisd meg a hálózat bejelentkezési oldalát, vagy keresd meg a kapcsolati hibát.",
        "Abre la página de acceso a la red o soluciona problemas de conexión.",
        "Ouvrez la page de connexion au réseau ou diagnostiquez votre connexion.",
        "Öffne die Anmeldeseite des Netzwerks oder behebe Verbindungsprobleme.",
        "打开网络登录页面或排查连接问题。",
        "Apri la pagina di accesso alla rete o risolvi i problemi di connessione.",
        "ネットワークのログインページを開いたり、接続の問題を調べたりできます。",
        "네트워크 로그인 페이지를 열거나 연결 문제를 해결합니다.",
        "Откройте страницу входа в сеть или устраните проблемы с подключением.",
        "Abra a página de login da rede ou solucione problemas de conexão.",
        "Ağ giriş sayfasını açın veya bağlantı sorunlarını giderin.",
        "Otwórz stronę logowania do sieci lub rozwiąż problemy z połączeniem.",
        "Відкрийте сторінку входу в мережу або усуньте проблеми зі з’єднанням.",
        "開啟網路登入頁面或排解連線問題。",
    ),
    "Diagnostics": translations(
        "Diagnosztika", "Diagnóstico", "Diagnostic", "Diagnose", "诊断", "Diagnostica", "診断",
        "진단", "Диагностика", "Diagnóstico", "Tanılama", "Diagnostyka", "Діагностика", "診斷",
    ),
})
