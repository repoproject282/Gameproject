#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "InvincibleHeroCharacter.generated.h"

class UCameraComponent;
class UInputAction;
class UInputMappingContext;
class USpringArmComponent;
struct FInputActionValue;

UENUM(BlueprintType)
enum class EInvincibleFlightState : uint8
{
    Hover,
    Cruise,
    Dive,
    Slingshot,
    Boost,
    WallSkim
};

/**
 * Momentum-driven mobile hero flight foundation.
 * Distances use Unreal centimetres; public speed reporting is converted to m/s.
 */
UCLASS(Blueprintable)
class INVINCIBLETELEMETRY_API AInvincibleHeroCharacter : public ACharacter
{
    GENERATED_BODY()

public:
    AInvincibleHeroCharacter(const FObjectInitializer& ObjectInitializer);

    virtual void BeginPlay() override;
    virtual void Tick(float DeltaSeconds) override;
    virtual void PawnClientRestart() override;
    virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;
    virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

    UFUNCTION(BlueprintPure, Category = "Invincible|Flight")
    EInvincibleFlightState GetFlightState() const { return FlightState; }

    UFUNCTION(BlueprintPure, Category = "Invincible|Flight")
    float GetDiveEnergy() const { return DiveEnergy; }

    UFUNCTION(BlueprintPure, Category = "Invincible|Flight")
    float GetSpeedMetersPerSecond() const;

    UFUNCTION(BlueprintPure, Category = "Invincible|Flight")
    float GetBoostMeter() const { return BoostMeter; }

    UFUNCTION(BlueprintImplementableEvent, Category = "Invincible|Flight")
    void OnFlightStateChanged(EInvincibleFlightState PreviousState, EInvincibleFlightState NewState);

protected:
    UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Invincible|Camera")
    TObjectPtr<USpringArmComponent> CameraBoom;

    UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Invincible|Camera")
    TObjectPtr<UCameraComponent> FollowCamera;

    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Invincible|Flight|Tuning", meta = (ClampMin = "1000.0"))
    float CruiseSpeedCmPerSecond = 8500.0f;

    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Invincible|Flight|Tuning", meta = (ClampMin = "1000.0"))
    float MaximumSpeedCmPerSecond = 11000.0f;

    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Invincible|Flight|Tuning", meta = (ClampMin = "100.0"))
    float FlightAccelerationCmPerSecondSquared = 5200.0f;

    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Invincible|Flight|Tuning", meta = (ClampMin = "0.0"))
    float CruiseDragPerSecond = 0.12f;

    UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Invincible|Flight|Tuning", meta = (ClampMin = "0.0"))
    float BoostDrainPerSecond = 0.22f;

private:
    void EnsureRuntimeInput();
    void InstallInputMapping();
    void RemoveInputMapping();
    void UpdateFlightPhysics(float DeltaSeconds);
    void UpdateFlightPresentation(float DeltaSeconds);
    bool CheckNearMiss();
    void SetFlightState(EInvincibleFlightState NewState);
    void OnForward(const FInputActionValue& Value);
    void OnStrafe(const FInputActionValue& Value);
    void OnLift(const FInputActionValue& Value);
    void OnPitch(const FInputActionValue& Value);
    void OnYaw(const FInputActionValue& Value);
    void OnBoostStarted(const FInputActionValue& Value);
    void OnBoostEnded(const FInputActionValue& Value);
    void OnBrakeStarted(const FInputActionValue& Value);
    void OnBrakeEnded(const FInputActionValue& Value);
    void OnLightAttackStarted(const FInputActionValue& Value);
    void OnHeavyAttackStarted(const FInputActionValue& Value);
    void ExecuteMeleeAttack(bool bHeavyAttack);

    UPROPERTY(Transient)
    TObjectPtr<UInputMappingContext> RuntimeMappingContext;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> ForwardAction;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> StrafeAction;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> LiftAction;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> PitchAction;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> YawAction;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> BoostAction;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> BrakeAction;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> LightAttackAction;

    UPROPERTY(Transient)
    TObjectPtr<UInputAction> HeavyAttackAction;

    EInvincibleFlightState FlightState = EInvincibleFlightState::Hover;
    FRotator BaseMeshRelativeRotation = FRotator::ZeroRotator;
    float ForwardInput = 0.0f;
    float StrafeInput = 0.0f;
    float LiftInput = 0.0f;
    float PitchInput = 0.0f;
    float YawInput = 0.0f;
    float DiveEnergy = 0.0f;
    float BoostMeter = 1.0f;
    float SlingshotStateSeconds = 0.0f;
    float BoostCameraLagSeconds = 0.0f;
    float LastActorYaw = 0.0f;
    float CurrentBankDegrees = 0.0f;
    float NextLightAttackSeconds = 0.0f;
    double LastLightAttackSeconds = -1.0;
    float NextHeavyAttackSeconds = 0.0f;
    uint8 LightComboStep = 0;
    bool bBoostHeld = false;
    bool bBrakeHeld = false;
    bool bInputMappingInstalled = false;
};
