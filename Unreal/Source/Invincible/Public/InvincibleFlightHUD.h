#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "InvincibleFlightHUD.generated.h"

/** Lightweight, runtime flight telemetry overlay for capture and playtesting. */
UCLASS()
class INVINCIBLE_API AInvincibleFlightHUD : public AHUD
{
    GENERATED_BODY()

public:
    virtual void DrawHUD() override;
};
