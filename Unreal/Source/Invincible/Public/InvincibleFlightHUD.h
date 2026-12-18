#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "Blueprint/UserWidget.h"
#include "InputCoreTypes.h"
#include "InvincibleFlightHUD.generated.h"

class UButton;
class UCanvasPanel;
class UTextBlock;

/** Runtime flight telemetry overlay and touch-action controls. */
UCLASS()
class INVINCIBLE_API AInvincibleFlightHUD : public AHUD
{
    GENERATED_BODY()

public:
    virtual void BeginPlay() override;
    virtual void DrawHUD() override;

private:
    UPROPERTY(Transient)
    TObjectPtr<class UInvincibleMobileControls> MobileControls;
};

/** Small native touch overlay that emits the same gamepad keys used by Enhanced Input. */
UCLASS()
class INVINCIBLE_API UInvincibleMobileControls : public UUserWidget
{
    GENERATED_BODY()

protected:
    virtual void NativeConstruct() override;

private:
    void AddActionButton(UCanvasPanel* Canvas, const FText& Label, const FKey& Key, float VerticalOffset);

    UFUNCTION()
    void BoostPressed();
    UFUNCTION()
    void BoostReleased();
    UFUNCTION()
    void BrakePressed();
    UFUNCTION()
    void BrakeReleased();
    UFUNCTION()
    void ClimbPressed();
    UFUNCTION()
    void ClimbReleased();
    UFUNCTION()
    void DivePressed();
    UFUNCTION()
    void DiveReleased();

    void SendKey(const FKey& Key, EInputEvent Event);
};
