#include <sourcemod>
#include <ripext>
#include <multicolors>
#include <sourcebridge_consts>

#pragma semicolon 1

#define DEBUG                       false

ConVar g_cvarEnabled;
ConVar g_cvarBridgeProtocol;
ConVar g_cvarBridgeHost;
ConVar g_cvarBridgePort;
ConVar g_cvarBridgeGateway;
ConVar g_cvarBridgeToken;
ConVar g_cvarSteamToken;
ConVar g_cvarIncoming;
ConVar g_cvarOutgoing;
ConVar g_cvarOutgoing_SystemName;
ConVar g_cvarOutgoing_SystemAvatarUrl;
ConVar g_cvarOutgoing_Chat_Mode;
ConVar g_cvarOutgoing_Chat_ZeroifyAtSign;
ConVar g_cvarOutgoing_IgnoreBots;
ConVar g_cvarOutgoing_IgnoreSourceTV;
ConVar g_cvarOutgoing_Join;
ConVar g_cvarOutgoing_Quit;
ConVar g_cvarOutgoing_DisplayMap;
ConVar g_cvarOutgoing_JoinQuit_ShowCount;
ConVar g_cvarRetry_Delay;

bool g_bEnabled = false;
char g_szBridgeProtocol[TARGET_URL_LENGTH];
char g_szBridgeHost[TARGET_URL_LENGTH];
int g_iBridgePort;
bool g_bAllowIncoming = false;
bool g_bAllowOutgoing = false;
bool g_bOutgoingChatZeroifyAtSign = false;
bool g_bOutgoingIgnoreBots = false;
bool g_bOutgoingIgnoreSourceTV = false;
bool g_bOutgoingJoin = false;
bool g_bOutgoingQuit = false;
bool g_bOutgoingDisplayMap = false;
bool g_bOutgoingJoinQuitCount = false;
float g_fRetryDelay = 0.0;
char g_szIncomingUrl[TARGET_URL_LENGTH];
char g_szOutgoingUrl[TARGET_URL_LENGTH];
char g_szBridgeGateway[MAX_NAME_LENGTH];
char g_szBridgeToken[TOKEN_LENGTH];
char g_szSteamToken[TOKEN_LENGTH];
char g_szPlayerAvatar[MAXPLAYERS+1][TARGET_URL_LENGTH];
char g_szSystemAvatar[TARGET_URL_LENGTH];
char g_szSystemName[MAX_NAME_LENGTH];

Handle g_hReadMessagesFromBridgeTimer = INVALID_HANDLE;
Handle g_hMapStartTimer = INVALID_HANDLE;

enum ClientType
{
    CLIENT_TYPE_INVALID = -1,
    CLIENT_TYPE_HUMAN = 0,
    CLIENT_TYPE_BOT = 1,
    CLIENT_TYPE_SOURCETV_PROXY = 2 
}

bool g_bInitialized = false;
ClientType g_iClientTypes[MAXPLAYERS+1] = { CLIENT_TYPE_INVALID, ... }; 
bool g_bClientSuccessfullyJoined[MAXPLAYERS+1] = { false, ... };

public Plugin:myinfo =
{
	name 			= SOURCEBRIDGE_PLUGIN_NAME,
	author 			= SOURCEBRIDGE_PLUGIN_AUTHOR,
	description 	= SOURCEBRIDGE_PLUGIN_DESCRIPTION,
	version 		= SOURCEBRIDGE_PLUGIN_VERSION,
	url 			= SOURCEBRIDGE_PLUGIN_WEBSITE
};

public OnPluginStart()
{
    char szServerName[MAX_NAME_LENGTH];
    GetConVarString(FindConVar("hostname"), szServerName, sizeof(szServerName));

    char szGameName[MAX_NAME_LENGTH];
    GetGameFolderName(szGameName, sizeof(szGameName));

    LoadTranslations("sourcebridge.phrases");

    g_cvarEnabled                       = CreateConVar("sm_sourcebridge_enabled",                   "1",                            "Enable Sourcebridge.",                                                                                                                                                 FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarBridgeProtocol                = CreateConVar("sm_sourcebridge_protocol",                  "http",                         "Protocol of your Matterbridge instance (http/https).\nIt takes effect after restart.",                                                                                 FCVAR_NONE);
    g_cvarBridgeHost                    = CreateConVar("sm_sourcebridge_host",                      "localhost",                    "Domain of where your Matterbridge instance is hosted.\nIt takes effect after restart.",                                                                                FCVAR_NONE);
    g_cvarBridgePort                    = CreateConVar("sm_sourcebridge_port",                      "1337",                         "Port on where your Matterbridge instance is running.\nIt takes effect after restart.",                                                                                 FCVAR_NONE,                         true, 0.0, true, 65535.0);
    g_cvarBridgeGateway                 = CreateConVar("sm_sourcebridge_gateway",                   szGameName,                     "Matterbridge gateway on where Sourcebridge should connect to.\nIt takes effect after restart.",                                                                        FCVAR_PROTECTED | FCVAR_UNLOGGED);
    g_cvarBridgeToken                   = CreateConVar("sm_sourcebridge_token",                     "",                             "Token of your Matterbridge gateway.\nIt takes effect after restart.",                                                                                                  FCVAR_PROTECTED | FCVAR_UNLOGGED);
    g_cvarSteamToken                    = CreateConVar("sm_sourcebridge_steam_token",               "",                             "Token for Steam API queries. Required for player avatars.\nIt takes effect after restart.",                                                                            FCVAR_PROTECTED | FCVAR_UNLOGGED);
    g_cvarIncoming                      = CreateConVar("sm_sourcebridge_incoming",                  "1",                            "Define whether Sourcebridge should print incoming messages.",                                                                                                          FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarOutgoing                      = CreateConVar("sm_sourcebridge_outgoing",                  "1",                            "Define whether Sourcebridge should send server chat messages.",                                                                                                        FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarOutgoing_SystemName           = CreateConVar("sm_sourcebridge_outgoing_system_name",      szServerName,                   "For outgoing messages. The name of system messages whenever they get send to the Matterbridge instance (join/leaves, kills, etc).\nIt takes effect after restart.",    FCVAR_NONE);
    g_cvarOutgoing_SystemAvatarUrl      = CreateConVar("sm_sourcebridge_outgoing_system_avatar",    "",                             "For outgoing messages. URL pointing to the avatar system messages should use.\nIt takes effect after restart.",                                                        FCVAR_PROTECTED | FCVAR_UNLOGGED);
    g_cvarOutgoing_Chat_Mode            = CreateConVar("sm_sourcebridge_outgoing_chat_mode",        "1",                            "For outgoing messages. Define the chat mode, it's a bitwise value representing all chat (1) or team chat (2).",                                                        FCVAR_NONE,                         true, 0.0, true, 3.0);
    g_cvarOutgoing_Chat_ZeroifyAtSign   = CreateConVar("sm_sourcebridge_outgoing_chat_zwsp_at",     "1",                            "For outgoing messages. Define whether the plugin should add a zero-width space after the @ sign in the messages.",                                                     FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarOutgoing_IgnoreBots           = CreateConVar("sm_sourcebridge_outgoing_ignore_bots",      "1",                            "For outgoing messages. For messages and events, anything coming from bots will be ignored.",                                                                           FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarOutgoing_IgnoreSourceTV       = CreateConVar("sm_sourcebridge_outgoing_ignore_sourcetv",  "1",                            "For outgoing messages. For messages and events, anything coming from a Source TV proxy will be ignored.",                                                              FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarOutgoing_Join                 = CreateConVar("sm_sourcebridge_outgoing_join",             "1",                            "For outgoing messages. Define whether the plugin should output join messages.",                                                                                        FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarOutgoing_Quit                 = CreateConVar("sm_sourcebridge_outgoing_quit",             "1",                            "For outgoing messages. Define whether the plugin should output leave messages.",                                                                                       FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarOutgoing_DisplayMap           = CreateConVar("sm_sourcebridge_outgoing_display_map",      "1",                            "For outgoing messages. Define whether the plugin should output the map name at the start of the game.",                                                                FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarOutgoing_JoinQuit_ShowCount   = CreateConVar("sm_sourcebridge_outgoing_joinquit_count",   "1",                            "For outgoing messages. Display playercount on each Join/Quit message. No effect if both sm_sourcebridge_outgoing_quit and sm_sourcebridge_outgoing_join are 0.",       FCVAR_NONE,                         true, 0.0, true, 1.0);
    g_cvarRetry_Delay                   = CreateConVar("sm_sourcebridge_retry_delay",               "3",                            "Define how much Sourcebridge should wait before querying new incoming messages.\nIt takes effect after restart.",                                                      FCVAR_NONE,                         true, 0.0);

    CreateConVar(							           "sm_sourcebridge_version",		            SOURCEBRIDGE_PLUGIN_VERSION,	"Sourcebridge version.",                                                                                                                                                FCVAR_NOTIFY | FCVAR_DONTRECORD);

    //Execute the config file
    AutoExecConfig(true, "sourcebridge");
}

public void OnConfigsExecuted()
{
    CacheConvars();

    if(g_bEnabled)
        g_hReadMessagesFromBridgeTimer = CreateTimer(g_fRetryDelay, ReadMessagesFromBridge, _, TIMER_REPEAT);

    g_bInitialized = true;
}

public void OnMapStart()
{
    #if DEBUG
    PrintToServer("[DEBUG] %s::OnMapStart() - Called.", __BINARY_NAME__);
    #endif
    if(g_bInitialized && g_bOutgoingDisplayMap && g_hMapStartTimer == INVALID_HANDLE)
    {
        #if DEBUG
        PrintToServer("[DEBUG] %s::OnMapStart() - Generating Timer_SendCurrentMap timer in 5 seconds.", __BINARY_NAME__);
        #endif
        g_hMapStartTimer = CreateTimer(5.0, Timer_SendCurrentMap);
    }
}

public Action Timer_SendCurrentMap(Handle timer, any param)
{
    #if DEBUG
    PrintToServer("[DEBUG] %s::Timer_SendCurrentMap() - Called. Client Count: %d", __BINARY_NAME__, GetClientCount(false));
    #endif
    g_hMapStartTimer = INVALID_HANDLE;
    if(GetClientCount(false) > 0)
    {
        char szMessage[MAX_MESSAGE_LENGTH], szMapname[MAX_NAME_LENGTH];
        GetCurrentMap(szMapname, sizeof(szMapname));
        Format(szMessage, sizeof(szMessage), "%T", "SourceBridge.Message.NewMap", LANG_SERVER, szMapname);
        SendMessageRest(g_szSystemName, szMessage, g_szSystemAvatar);
    }

    return Plugin_Stop;
}

void CacheConvars()
{
    g_bEnabled = GetConVarBool(g_cvarEnabled);
    GetConVarString(g_cvarBridgeProtocol, g_szBridgeProtocol, sizeof(g_szBridgeProtocol));
    GetConVarString(g_cvarBridgeHost, g_szBridgeHost, sizeof(g_szBridgeHost));
    g_iBridgePort = GetConVarInt(g_cvarBridgePort);
    g_bAllowIncoming = GetConVarBool(g_cvarIncoming);
    g_bAllowOutgoing = GetConVarBool(g_cvarOutgoing);
    g_bOutgoingChatZeroifyAtSign = GetConVarBool(g_cvarOutgoing_Chat_ZeroifyAtSign);
    g_bOutgoingIgnoreBots = GetConVarBool(g_cvarOutgoing_IgnoreBots);
    g_bOutgoingIgnoreSourceTV = GetConVarBool(g_cvarOutgoing_IgnoreSourceTV);
    g_bOutgoingJoin = GetConVarBool(g_cvarOutgoing_Join);
    g_bOutgoingQuit = GetConVarBool(g_cvarOutgoing_Quit);
    g_bOutgoingDisplayMap = GetConVarBool(g_cvarOutgoing_DisplayMap);
    g_bOutgoingJoinQuitCount = GetConVarBool(g_cvarOutgoing_JoinQuit_ShowCount);
    g_fRetryDelay = GetConVarFloat(g_cvarRetry_Delay);
    FormatEx(g_szIncomingUrl, sizeof(g_szIncomingUrl), "%s://%s:%d/api/messages", g_szBridgeProtocol, g_szBridgeHost, g_iBridgePort);
    FormatEx(g_szOutgoingUrl, sizeof(g_szOutgoingUrl), "%s://%s:%d/api/message", g_szBridgeProtocol, g_szBridgeHost, g_iBridgePort);
    GetConVarString(g_cvarBridgeGateway, g_szBridgeGateway, sizeof(g_szBridgeGateway));
    GetConVarString(g_cvarBridgeToken, g_szBridgeToken, sizeof(g_szBridgeToken));
    GetConVarString(g_cvarSteamToken, g_szSteamToken, sizeof(g_szSteamToken));
    GetConVarString(g_cvarOutgoing_SystemAvatarUrl, g_szSystemAvatar, sizeof(g_szSystemAvatar));
    GetConVarString(g_cvarOutgoing_SystemName, g_szSystemName, sizeof(g_szSystemName));

    //once cached, delete current task
    delete g_hReadMessagesFromBridgeTimer;
}

public Action ReadMessagesFromBridge(Handle timer, any param)
{
    if(g_bAllowIncoming)
    {
        #if DEBUG
        PrintToServer("[DEBUG] %s::ReadMessagesFromBridge() - Executing ReadMessagesFromBridge, procecssing GET request.", __BINARY_NAME__);
        #endif
        HTTPRequest http_hRequest = new HTTPRequest(g_szIncomingUrl); 
        http_hRequest.SetHeader("Authorization", "Bearer %s", g_szBridgeToken); 
        http_hRequest.Get(OnMessagesReceived);
    }

    return Plugin_Continue;
}

public void OnMessagesReceived(HTTPResponse hRawResponse, any uValue)
{
    if(!g_bInitialized)
        return;

    #if DEBUG
    PrintToServer("[DEBUG] %s::OnMessagesReceived() - Got a response, processing.", __BINARY_NAME__);
    PrintToServer("[DEBUG] %s::OnMessagesReceived() - Response: %i", __BINARY_NAME__, hRawResponse.Status);
    #endif

    if(hRawResponse.Status == HTTPStatus_OK)
    {
        char szRawResponse[4096]; //probably limited to 1024 anyway, same as AMXX's GRIP

        hRawResponse.Data.ToString(szRawResponse, sizeof(szRawResponse));

        #if DEBUG
        PrintToServer("[DEBUG] %s::OnMessagesReceived() - JSON String: %s", __BINARY_NAME__, szRawResponse);
        #endif

        JSONArray hJsonResponse = view_as<JSONArray>(JSONArray.FromString(szRawResponse));

        for(int x = 0; x < hJsonResponse.Length;x++)
        {
            JSONObject hJsonMessage = view_as<JSONObject>(hJsonResponse.Get(x));
            char szUsername[MAX_NAME_LENGTH], szText[MESSAGE_LENGTH];

            hJsonMessage.GetString("username", szUsername, sizeof(szUsername));
            hJsonMessage.GetString("text", szText, sizeof(szText));

            ReplaceString(szText, sizeof(szText), "{", "\\{");
            ReplaceString(szText, sizeof(szText), "}", "\\}");

            CPrintToChatAll("\x01{green}%s\x01 : %s\x01", szUsername, szText);

            delete hJsonMessage;
        }

        delete hJsonResponse;
    }
    #if DEBUG
    else
        PrintToServer("[DEBUG] %s::OnMessagesReceived() - Failed to access URL", __BINARY_NAME__);
    #endif
}  

public Action OnClientSayCommand(int iClient, const char[] szCommand, const char[] szArgs)
{
    if(!g_bInitialized || g_cvarOutgoing_Chat_Mode.IntValue == 0)
        return Plugin_Continue;

    if(StrEqual(szCommand, "say", true) && !(g_cvarOutgoing_Chat_Mode.IntValue & CHAT_TYPE_ALL))
        return Plugin_Continue;
        
    if(StrEqual(szCommand, "say_team", true) && !(g_cvarOutgoing_Chat_Mode.IntValue & CHAT_TYPE_TEAM))
        return Plugin_Continue;

    if(g_bAllowOutgoing)
    {
        #if DEBUG
        PrintToServer("[DEBUG] %s::OnClientSayCommand() - I want to send %N's message to the bridge: %s.", __BINARY_NAME__, iClient, szArgs);
        #endif
        char szUsername[MAX_NAME_LENGTH], szText[MESSAGE_LENGTH];
        GetClientName(iClient, szUsername, sizeof(szUsername));
        strcopy(szText, sizeof(szText), szArgs);
        if(g_bOutgoingChatZeroifyAtSign)
        {
            #if DEBUG
            PrintToServer("[DEBUG] %s::OnClientSayCommand() - Zeroifing at sign.", __BINARY_NAME__);
            #endif
            ReplaceString(szText, sizeof(szText), "@", "@​");
        }

        #if DEBUG
        PrintToServer("[DEBUG] %s::OnClientSayCommand() - Calling SendMessageRest().", __BINARY_NAME__);
        #endif
        SendMessageRest(szUsername, szText, g_szPlayerAvatar[iClient]);
    }

    return Plugin_Continue;
}  

public void OnClientConnected(int iClient)
{
    if(IsFakeClient(iClient))
        g_iClientTypes[iClient] = CLIENT_TYPE_BOT;
    else if(IsClientSourceTV(iClient))
        g_iClientTypes[iClient] = CLIENT_TYPE_SOURCETV_PROXY;
    else
        g_iClientTypes[iClient] = CLIENT_TYPE_HUMAN;
}

public void OnClientPutInServer(int iClient)
{
    if(g_bAllowOutgoing && g_bOutgoingJoin && AllowMessageOfClient(iClient))
    {
        g_bClientSuccessfullyJoined[iClient] = true;

        char szMessage[MAX_MESSAGE_LENGTH];
        Format(szMessage, sizeof(szMessage), "%T", "SourceBridge.Message.Joined", LANG_SERVER, iClient);

        if(g_bOutgoingJoinQuitCount)
        {
            char szCount[16];
            Format(szCount, sizeof(szCount), " [%d/%d]", GetCurrentPlayers(), GetMaxHumanPlayers());
            StrCat(szMessage, sizeof(szMessage), szCount);
        }

        SendMessageRest(g_szSystemName, szMessage, g_szSystemAvatar);
    }
}

public void OnClientAuthorized(int iClient, const char[] szAuth)
{
    if(g_iClientTypes[iClient] == CLIENT_TYPE_HUMAN)
    {
        if(strlen(g_szSteamToken) > 0)
        {
            char szApiUrl[TARGET_URL_LENGTH], sSteamId64[MAX_NAME_LENGTH];
            GetClientAuthId(iClient, AuthId_SteamID64, sSteamId64, sizeof(sSteamId64), true);
            Format(szApiUrl, sizeof(szApiUrl), "http://api.steampowered.com/ISteamUser/GetPlayerSummaries/v0002/?key=%s&steamids=%s", g_szSteamToken, sSteamId64);
            HTTPRequest http_hSteamReq = new HTTPRequest(szApiUrl); 
            http_hSteamReq.Get(OnPlayerSummaries, iClient);
        }
    }
    else
        g_szPlayerAvatar[iClient] = "";
}

public void OnClientDisconnect(int iClient)
{
    if(g_bAllowOutgoing && g_bOutgoingQuit && AllowMessageOfClient(iClient) && g_bClientSuccessfullyJoined[iClient])
    {
        g_bClientSuccessfullyJoined[iClient] = false;

        char szMessage[MAX_MESSAGE_LENGTH];
        Format(szMessage, sizeof(szMessage), "%T", "SourceBridge.Message.Left", LANG_SERVER, iClient);

        if(g_bOutgoingJoinQuitCount)
        {
            char szCount[16];
            Format(szCount, sizeof(szCount), " [%d/%d]", GetCurrentPlayers()-1, GetMaxHumanPlayers());
            StrCat(szMessage, sizeof(szMessage), szCount);
        }

        SendMessageRest(g_szSystemName, szMessage, g_szSystemAvatar);
    }

    g_iClientTypes[iClient] = CLIENT_TYPE_INVALID;
}

public void OnPlayerSummaries(HTTPResponse hRawResponse, any iClient)
{
    #if DEBUG
    PrintToServer("[DEBUG] %s::OnPlayerSummaries() - Got a response, processing.", __BINARY_NAME__);
    PrintToServer("[DEBUG] %s::OnPlayerSummaries() - Response: %i", __BINARY_NAME__, hRawResponse.Status);
    #endif

    if(hRawResponse.Status == HTTPStatus_OK)
    {
        char szRawResponse[4096];
        hRawResponse.Data.ToString(szRawResponse, sizeof(szRawResponse));
        #if DEBUG
        PrintToServer("[DEBUG] %s::OnPlayerSummaries() - JSON String: %s", __BINARY_NAME__, szRawResponse);
        #endif

        //this problably needs a refactor
        //pull requests welcomed
        JSONObject hJsonResponse = JSONObject.FromString(szRawResponse);
        JSONObject hJsonResponseObject = view_as<JSONObject>(hJsonResponse.Get("response"));
        JSONArray hPlayersArray = view_as<JSONArray>(hJsonResponseObject.Get("players"));
        JSONObject hPlayerSummaryObject = view_as<JSONObject>(hPlayersArray.Get(0));
        hPlayerSummaryObject.GetString("avatarfull", g_szPlayerAvatar[iClient], sizeof(g_szPlayerAvatar));
        #if DEBUG
        PrintToServer("[DEBUG] %s::OnPlayerSummaries() - Avatar of Client %d is %s", __BINARY_NAME__, iClient, g_szPlayerAvatar[iClient]);
        #endif

        delete hJsonResponse;
        delete hJsonResponseObject;
        delete hPlayersArray;
        delete hPlayerSummaryObject;
    }
}

void SendMessageRest(const char[] szUsername, const char[] szText, const char[] szAvatar, const char[] szId = "")
{
    JSONObject hPayload = new JSONObject();

    #if DEBUG
    {
        PrintToServer("[DEBUG] %s::SendMessageRest() - Reached SendMessageRest().", __BINARY_NAME__);
        PrintToServer("[DEBUG] %s::SendMessageRest() - __ Preparing payload __", __BINARY_NAME__);
        PrintToServer("[DEBUG] %s::SendMessageRest() - text : %s", __BINARY_NAME__, szText);
        PrintToServer("[DEBUG] %s::SendMessageRest() - username : %s", __BINARY_NAME__, szUsername);
        PrintToServer("[DEBUG] %s::SendMessageRest() - avatar : %s", __BINARY_NAME__, szAvatar);
        PrintToServer("[DEBUG] %s::SendMessageRest() - gateway : %s", __BINARY_NAME__, g_szBridgeGateway);
        PrintToServer("[DEBUG] %s::SendMessageRest() - id : %s", __BINARY_NAME__, szId);
        PrintToServer("[DEBUG] %s::SendMessageRest() - g_szOutgoingUrl : %s", __BINARY_NAME__, g_szOutgoingUrl);
        PrintToServer("[DEBUG] %s::SendMessageRest() - g_szBridgeGateway : %s", __BINARY_NAME__, g_szBridgeGateway);
    }
    #endif
    hPayload.SetString("text", szText);
    hPayload.SetString("username", szUsername);
    hPayload.SetString("avatar", szAvatar); //todo, get avatar from steam API
    hPayload.SetString("gateway", g_szBridgeGateway);
    hPayload.SetString("id", szId);

    HTTPRequest http_hRequest = new HTTPRequest(g_szOutgoingUrl);
    http_hRequest.SetHeader("Authorization", "Bearer %s", g_szBridgeToken); 
    http_hRequest.Post(hPayload, OnMessagesSent);
    delete hPayload;  
}

public void OnMessagesSent(HTTPResponse hRawResponse, any uValue)
{
    #if DEBUG
    PrintToServer("[DEBUG] %s::OnMessagesSent() - Processing OnMessageSent().", __BINARY_NAME__);
    PrintToServer("[DEBUG] %s::OnMessagesSent() - Got a response, processing.", __BINARY_NAME__);
    PrintToServer("[DEBUG] %s::OnMessagesSent() - Response: %i", __BINARY_NAME__, hRawResponse.Status);
    #endif
    // todo: should we store info about the succesful sent message?
    if(hRawResponse.Status == HTTPStatus_OK)
    {
        char szRawResponse[4096]; //probably limited to 1024 anyway, same as AMXX's GRIP

        hRawResponse.Data.ToString(szRawResponse, sizeof(szRawResponse));

        #if DEBUG
        PrintToServer("[DEBUG] %s::OnMessagesSent() - JSON String: %s", __BINARY_NAME__, szRawResponse);
        #endif
    }
}

stock int GetCurrentPlayers()
{
    int iRetVal = 0;

    for(new iClient = 1; iClient <= MaxClients; iClient++)
    {
        if(IsClientConnected(iClient) && (!IsFakeClient(iClient) || (IsFakeClient(iClient) && !g_bOutgoingIgnoreBots) || (IsClientSourceTV(iClient) && !g_bOutgoingIgnoreSourceTV)))
            iRetVal++;
    }

    return iRetVal;
}

stock bool AllowMessageOfClient(int iClient)
{
    if(g_iClientTypes[iClient] == CLIENT_TYPE_HUMAN)
        return true;
    else if(g_iClientTypes[iClient] == CLIENT_TYPE_BOT)
        return !g_bOutgoingIgnoreBots;
    else if(g_iClientTypes[iClient] == CLIENT_TYPE_SOURCETV_PROXY)
        return !g_bOutgoingIgnoreSourceTV;

    return false;
}