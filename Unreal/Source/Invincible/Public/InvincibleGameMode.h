#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "InvincibleGameMode.generated.h"

/** Native game mode for the first playable flight-and-combat test slice. */
UCLASS(Blueprintable)
class INVINCIBLE_API AInvincibleGameMode : public AGameModeBase
{
    GENERATED_BODY()

public:
    AInvincibleGameMode();
    virtual void BeginPlay() override;

private:
    void SpawnCombatTrainingTargets();
};
