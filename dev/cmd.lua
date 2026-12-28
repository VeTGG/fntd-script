-- Отладка: завершить матч тем же путём, что после последнего босса с наградой.
appendfile("FNTD_stats.txt", "== проверка: досрочный конец матча\n")
game.ReplicatedStorage.Values:SetAttribute("BossesKilled", 19)
