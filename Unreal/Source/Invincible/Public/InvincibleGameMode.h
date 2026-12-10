#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "InvincibleGameMode.generated.h"

/** Minimal native game mode for the first playable flight test slice. */
UCLASS(Blueprintable)
class INVINCIBLE_API AInvincibleGameMode : public AGameModeBase
{
    GENERATED_BODY()

public:
    AInvincibleGameMode();
};
