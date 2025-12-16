#if defined _sourcebridge_const_included
	#endinput
#endif
#define _sourcebridge_const_included

#define INCOMING_BUFFER_LENGTH              10240
#define SERVER_RESPONSE_LENGTH              5120
#define TARGET_URL_LENGTH                   2048
#define MESSAGE_LENGTH                      1024
#define BASE_URL_LENGTH                     512
#define JSON_PARAMETER_LENGTH               512
#define TOKEN_LENGTH                        128
#define SHORT_LENGTH                        16
#define PREFIX_LENGTH                       8
#define CVARLIST_TRIES                      6 //cannot be more than 6, inclusive, starts from 0
#define IP_REGEX                            "((?:(?:25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])\.){2})((?:25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])\.(?:25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9]))"
#define CVARQUERY_FORMAT                    "^"%s^" is ^"%s^"^n"
#define STATS_FORMAT                        "CPU   In    Out   Uptime  Users   FPS    Players^n%s^n"
#define REGEX_STEAMID_PATTERN               "^^STEAM_(0|1):(0|1):\d+$"
#define SYSMES_ID                           "0xDEADBEEF"
#define TEAM_COLOR_PLACEHOLDER              "$%&/"

#define CHAT_TYPE_ALL               		(1<<0)
#define CHAT_TYPE_TEAM              		(1<<1)

#define SOURCEBRIDGE_PLUGIN_NAME            "Sourcebridge"
#define SOURCEBRIDGE_PLUGIN_AUTHOR          "szGabu"
#define SOURCEBRIDGE_PLUGIN_DESCRIPTION     "Allows chat connectivity between SRCDS and a Matterbridge instance"
#define SOURCEBRIDGE_PLUGIN_VERSION         "25w44b"
#define SOURCEBRIDGE_PLUGIN_WEBSITE 		"https://github.com/szGabu/Sourcebridge/"