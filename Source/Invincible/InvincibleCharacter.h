#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "GameFramework/GameModeBase.h"
#include "InputActionValue.h"
#include "InvincibleCharacter.generated.h"

class UCameraComponent;
class USpringArmComponent;
class UInputAction;
class UInputMappingContext;

UCLASS()
class AInvincibleCharacter : public ACharacter
{
    GENERATED_BODY()

public:
    AInvincibleCharacter();
    virtual void Tick(float DeltaSeconds) override;
    virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

protected:
    virtual void BeginPlay() override;

private:
    UPROPERTY(VisibleAnywhere, Category="Camera")
    TObjectPtr<USpringArmComponent> CameraBoom;

    UPROPERTY(VisibleAnywhere, Category="Camera")
    TObjectPtr<UCameraComponent> FollowCamera;

    UPROPERTY(Transient)
    TObjectPtr<UInputMappingContext> RuntimeMappingContext;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> MoveForwardAction;
    UPROPERTY(Transient)
    TObjectPtr<UInputAction> MoveRightAction;
    UPROPERTY(Transient)
    TObjectPtr<UInputAction> LookYawAction;
    UPROPERTY(Transient)
    TObjectPtr<UInputAction> LookPitchAction;
    UPROPERTY(Transient)
    TObjectPtr<UInputAction> AscendAction;
    UPROPERTY(Transient)
    TObjectPtr<UInputAction> DescendAction;
    UPROPERTY(Transient)
    TObjectPtr<UInputAction> FlightToggleAction;
    UPROPERTY(Transient)
    TObjectPtr<UInputAction> BoostAction;
    UPROPERTY(Transient)
    TObjectPtr<UInputAction> JumpAction;

    bool bIsFlying = false;
    bool bIsBoosting = false;
    float GroundMaxSpeed = 700.0f;
    float CruiseMaxSpeed = 1900.0f;
    float BoostMaxSpeed = 3600.0f;
    float GroundFOV = 82.0f;
    float FlightFOV = 88.0f;
    float BoostFOV = 101.0f;

    void HandleMoveForward(const FInputActionValue& Value);
    void HandleMoveRight(const FInputActionValue& Value);
    void HandleLookYaw(const FInputActionValue& Value);
    void HandleLookPitch(const FInputActionValue& Value);
    void HandleAscend(const FInputActionValue& Value);
    void HandleDescend(const FInputActionValue& Value);
    void ToggleFlight(const FInputActionValue& Value);
    void SetBoost(const FInputActionValue& Value);
    void StopBoost(const FInputActionValue& Value);
};

UCLASS()
class AInvincibleGameMode : public AGameModeBase
{
    GENERATED_BODY()

public:
    AInvincibleGameMode();
};
