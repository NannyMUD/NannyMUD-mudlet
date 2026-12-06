-- The command each line talks with, by its channel name ('club_' left off): what a chat tab's
-- box sends with, and with "to" after it what a conversation answers a tell from that line with.
-- 'nanny chat cmd' and a command learned from use come before this list.

NannyBasics = NannyBasics or {}
NannyBasics.LINE_CMDS = {
  as_syndicate = "AS",
  barbers      = "Rz",
  charmers     = "CH",
  chatclub     = "Chat",
  diners       = "ND",
  explorers    = "Ex",
  geeks        = "iq",
  guitarists   = "G",
  paragon      = "Paragon",
  questers     = "Q",
  rps          = "RPS",
  traders      = "Trade",
  treasure     = "TC",
  voters       = "vot",
}
return NannyBasics.LINE_CMDS
