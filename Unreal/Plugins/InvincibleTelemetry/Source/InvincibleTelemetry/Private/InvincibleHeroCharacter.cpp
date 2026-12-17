#include "InvincibleHeroCharacter.h"

#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"
#include "GameFramework/Character.h"
#include "GameFramework/DamageType.h"
#include "Components/PrimitiveComponent.h"
#include "GameFramework/SpringArmComponent.h"
#include "InputAction.h"
#include "InputMappingContext.h"
#include "InputModifiers.h"
#include "InvincibleTelemetrySubsystem.h"
#include "Engine/LocalPlayer.h"
#include "Engine/World.h"
#include "Engine/EngineTypes.h"
#include "InputCoreTypes.h"

AInvincibleHeroCharacter::AInvincibleHeroCharacter(const FObjectInitializer& ObjectInitializer)
    : Super(ObjectInitializer)
{
    PrimaryActorTick.bCanEverTick = true;
    PrimaryActorTick.TickGroup = TG_PrePhysics;

    GetCapsuleComponent()->InitCapsuleSize(42.0f, 96.0f);
    bUseControllerRotationPitch = true;
    bUseControllerRotationYaw = true;
    bUseControllerRotationRoll = false;

    UCharacterMovementComponent* Movement = GetCharacterMovement();
    Movement->SetMovementMode(MOVE_Flying);
    Movement->GravityScale = 0.0f;
    Movement->MaxFlySpeed = MaximumSpeedCmPerSecond;
    Movement->MaxAcceleration = FlightAccelerationCmPerSecondSquared;
    Movement->BrakingDecelerationFlying = 420.0f;
    Movement->bOrientRotationToMovement = false;
    Movement->bUseControllerDesiredRotation = false;

    CameraBoom = CreateDefaultSubobject<USpringArmComponent>(TEXT("FlightCameraBoom"));
    CameraBoom->SetupAttachment(RootComponent);
    CameraBoom->TargetArmLength = 520.0f;
    CameraBoom->SocketOffset = FVector(0.0f, 55.0f, 90.0f);
    CameraBoom->bUsePawnControlRotation = true;
    CameraBoom->bEnableCameraLag = true;
    CameraBoom->CameraLagSpeed = 8.0f;
    CameraBoom->bEnableCameraRotationLag = true;
    CameraBoom->CameraRotationLagSpeed = 10.0f;

    FollowCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FlightCamera"));
    FollowCamera->SetupAttachment(CameraBoom, USpringArmComponent::SocketName);
    FollowCamera->bUsePawnControlRotation = false;

    Tags.AddUnique(TEXT("InvincibleHero"));
}

void AInvincibleHeroCharacter::BeginPlay()
{
    Super::BeginPlay();
    if (GetMesh())
    {
        BaseMeshRelativeRotation = GetMesh()->GetRelativeRotation();
    }
    LastActorYaw = GetActorRotation().Yaw;

    if (UCharacterMovementComponent* Movement = GetCharacterMovement())
    {
        Movement->SetMovementMode(MOVE_Flying);
        Movement->GravityScale = 0.0f;
        Movement->MaxFlySpeed = MaximumSpeedCmPerSecond;
        Movement->MaxAcceleration = FlightAccelerationCmPerSecondSquared;
    }

    EnsureRuntimeInput();
    InstallInputMapping();
}

void AInvincibleHeroCharacter::Tick(float DeltaSeconds)
{
    Super::Tick(DeltaSeconds);
    if (DeltaSeconds <= SMALL_NUMBER)
    {
        return;
    }

    UpdateFlightPhysics(DeltaSeconds);
    UpdateFlightPresentation(DeltaSeconds);
}

void AInvincibleHeroCharacter::PawnClientRestart()
{
    Super::PawnClientRestart();
    EnsureRuntimeInput();
    InstallInputMapping();
}

void AInvincibleHeroCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
    Super::SetupPlayerInputComponent(PlayerInputComponent);
    EnsureRuntimeInput();

    UEnhancedInputComponent* EnhancedInput = Cast<UEnhancedInputComponent>(PlayerInputComponent);
    if (!EnhancedInput)
    {
        UE_LOG(LogTemp, Error, TEXT("Invincible hero requires Enhanced Input; received %s."),
            *GetNameSafe(PlayerInputComponent));
        return;
    }

    EnhancedInput->BindAction(ForwardAction, ETriggerEvent::Triggered, this, &AInvincibleHeroCharacter::OnForward);
    EnhancedInput->BindAction(ForwardAction, ETriggerEvent::Completed, this, &AInvincibleHeroCharacter::OnForward);
    EnhancedInput->BindAction(StrafeAction, ETriggerEvent::Triggered, this, &AInvincibleHeroCharacter::OnStrafe);
    EnhancedInput->BindAction(StrafeAction, ETriggerEvent::Completed, this, &AInvincibleHeroCharacter::OnStrafe);
    EnhancedInput->BindAction(LiftAction, ETriggerEvent::Triggered, this, &AInvincibleHeroCharacter::OnLift);
    EnhancedInput->BindAction(LiftAction, ETriggerEvent::Completed, this, &AInvincibleHeroCharacter::OnLift);
    EnhancedInput->BindAction(PitchAction, ETriggerEvent::Triggered, this, &AInvincibleHeroCharacter::OnPitch);
    EnhancedInput->BindAction(PitchAction, ETriggerEvent::Completed, this, &AInvincibleHeroCharacter::OnPitch);
    EnhancedInput->BindAction(YawAction, ETriggerEvent::Triggered, this, &AInvincibleHeroCharacter::OnYaw);
    EnhancedInput->BindAction(YawAction, ETriggerEvent::Completed, this, &AInvincibleHeroCharacter::OnYaw);
    EnhancedInput->BindAction(BoostAction, ETriggerEvent::Started, this, &AInvincibleHeroCharacter::OnBoostStarted);
    EnhancedInput->BindAction(BoostAction, ETriggerEvent::Completed, this, &AInvincibleHeroCharacter::OnBoostEnded);
    EnhancedInput->BindAction(BoostAction, ETriggerEvent::Canceled, this, &AInvincibleHeroCharacter::OnBoostEnded);
    EnhancedInput->BindAction(BrakeAction, ETriggerEvent::Started, this, &AInvincibleHeroCharacter::OnBrakeStarted);
    EnhancedInput->BindAction(BrakeAction, ETriggerEvent::Completed, this, &AInvincibleHeroCharacter::OnBrakeEnded);
    EnhancedInput->BindAction(BrakeAction, ETriggerEvent::Canceled, this, &AInvincibleHeroCharacter::OnBrakeEnded);
    EnhancedInput->BindAction(LightAttackAction, ETriggerEvent::Started, this, &AInvincibleHeroCharacter::OnLightAttackStarted);
    EnhancedInput->BindAction(HeavyAttackAction, ETriggerEvent::Started, this, &AInvincibleHeroCharacter::OnHeavyAttackStarted);
    InstallInputMapping();
}

void AInvincibleHeroCharacter::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
    RemoveInputMapping();
    Super::EndPlay(EndPlayReason);
}

void AInvincibleHeroCharacter::EnsureRuntimeInput()
{
    if (RuntimeMappingContext)
    {
        return;
    }

    RuntimeMappingContext = NewObject<UInputMappingContext>(this, TEXT("InvincibleRuntimeFlightMapping"));
    const auto MakeAction = [this](const TCHAR* Name, EInputActionValueType Type)
    {
        UInputAction* Action = NewObject<UInputAction>(this, Name);
        Action->ValueType = Type;
        return Action;
    };

    ForwardAction = MakeAction(TEXT("FlightForward"), EInputActionValueType::Axis1D);
    StrafeAction = MakeAction(TEXT("FlightStrafe"), EInputActionValueType::Axis1D);
    LiftAction = MakeAction(TEXT("FlightLift"), EInputActionValueType::Axis1D);
    PitchAction = MakeAction(TEXT("FlightPitch"), EInputActionValueType::Axis1D);
    YawAction = MakeAction(TEXT("FlightYaw"), EInputActionValueType::Axis1D);
    BoostAction = MakeAction(TEXT("FlightBoost"), EInputActionValueType::Boolean);
    BrakeAction = MakeAction(TEXT("FlightBrake"), EInputActionValueType::Boolean);
    LightAttackAction = MakeAction(TEXT("CombatLightAttack"), EInputActionValueType::Boolean);
    HeavyAttackAction = MakeAction(TEXT("CombatHeavyAttack"), EInputActionValueType::Boolean);

    RuntimeMappingContext->MapKey(ForwardAction, EKeys::W);
    RuntimeMappingContext->MapKey(ForwardAction, EKeys::Gamepad_LeftStick_Up);
    auto& Backward = RuntimeMappingContext->MapKey(ForwardAction, EKeys::S);
    Backward.Modifiers.Add(NewObject<UInputModifierNegate>(RuntimeMappingContext));
    auto& GamepadBackward = RuntimeMappingContext->MapKey(ForwardAction, EKeys::Gamepad_LeftStick_Down);
    GamepadBackward.Modifiers.Add(NewObject<UInputModifierNegate>(RuntimeMappingContext));

    RuntimeMappingContext->MapKey(StrafeAction, EKeys::D);
    RuntimeMappingContext->MapKey(StrafeAction, EKeys::Gamepad_LeftStick_Right);
    auto& Left = RuntimeMappingContext->MapKey(StrafeAction, EKeys::A);
    Left.Modifiers.Add(NewObject<UInputModifierNegate>(RuntimeMappingContext));
    auto& GamepadLeft = RuntimeMappingContext->MapKey(StrafeAction, EKeys::Gamepad_LeftStick_Left);
    GamepadLeft.Modifiers.Add(NewObject<UInputModifierNegate>(RuntimeMappingContext));

    RuntimeMappingContext->MapKey(LiftAction, EKeys::SpaceBar);
    RuntimeMappingContext->MapKey(LiftAction, EKeys::Gamepad_FaceButton_Bottom);
    auto& Descend = RuntimeMappingContext->MapKey(LiftAction, EKeys::LeftControl);
    Descend.Modifiers.Add(NewObject<UInputModifierNegate>(RuntimeMappingContext));
    auto& GamepadDescend = RuntimeMappingContext->MapKey(LiftAction, EKeys::Gamepad_FaceButton_Right);
    GamepadDescend.Modifiers.Add(NewObject<UInputModifierNegate>(RuntimeMappingContext));

    // DualSense and other standard Android gamepads use Unreal's generic Gamepad keys.
    RuntimeMappingContext->MapKey(PitchAction, EKeys::MouseY);
    RuntimeMappingContext->MapKey(PitchAction, EKeys::Gamepad_RightStick_Up);
    auto& GamepadPitchDown = RuntimeMappingContext->MapKey(PitchAction, EKeys::Gamepad_RightStick_Down);
    GamepadPitchDown.Modifiers.Add(NewObject<UInputModifierNegate>(RuntimeMappingContext));
    RuntimeMappingContext->MapKey(YawAction, EKeys::MouseX);
    RuntimeMappingContext->MapKey(YawAction, EKeys::Gamepad_RightStick_Right);
    auto& GamepadYawLeft = RuntimeMappingContext->MapKey(YawAction, EKeys::Gamepad_RightStick_Left);
    GamepadYawLeft.Modifiers.Add(NewObject<UInputModifierNegate>(RuntimeMappingContext));

    RuntimeMappingContext->MapKey(BoostAction, EKeys::LeftShift);
    RuntimeMappingContext->MapKey(BoostAction, EKeys::Gamepad_RightTrigger);
    RuntimeMappingContext->MapKey(BoostAction, EKeys::Gamepad_RightShoulder);
    RuntimeMappingContext->MapKey(BrakeAction, EKeys::LeftAlt);
    RuntimeMappingContext->MapKey(BrakeAction, EKeys::Gamepad_LeftTrigger);
    RuntimeMappingContext->MapKey(BrakeAction, EKeys::Gamepad_LeftShoulder);
    RuntimeMappingContext->MapKey(LightAttackAction, EKeys::LeftMouseButton);
    RuntimeMappingContext->MapKey(LightAttackAction, EKeys::Gamepad_FaceButton_Left);
    RuntimeMappingContext->MapKey(HeavyAttackAction, EKeys::RightMouseButton);
    RuntimeMappingContext->MapKey(HeavyAttackAction, EKeys::Gamepad_FaceButton_Top);
}

void AInvincibleHeroCharacter::InstallInputMapping()
{
    if (bInputMappingInstalled || !RuntimeMappingContext)
    {
        return;
    }

    APlayerController* PlayerController = Cast<APlayerController>(GetController());
    ULocalPlayer* LocalPlayer = PlayerController ? PlayerController->GetLocalPlayer() : nullptr;
    UEnhancedInputLocalPlayerSubsystem* Subsystem =
        LocalPlayer ? LocalPlayer->GetSubsystem<UEnhancedInputLocalPlayerSubsystem>() : nullptr;
    if (Subsystem)
    {
        Subsystem->AddMappingContext(RuntimeMappingContext, 0);
        bInputMappingInstalled = true;
    }
}

void AInvincibleHeroCharacter::RemoveInputMapping()
{
    if (!bInputMappingInstalled || !RuntimeMappingContext)
    {
        return;
    }

    APlayerController* PlayerController = Cast<APlayerController>(GetController());
    ULocalPlayer* LocalPlayer = PlayerController ? PlayerController->GetLocalPlayer() : nullptr;
    UEnhancedInputLocalPlayerSubsystem* Subsystem =
        LocalPlayer ? LocalPlayer->GetSubsystem<UEnhancedInputLocalPlayerSubsystem>() : nullptr;
    if (Subsystem)
    {
        Subsystem->RemoveMappingContext(RuntimeMappingContext);
    }
    bInputMappingInstalled = false;
}

void AInvincibleHeroCharacter::UpdateFlightPhysics(float DeltaSeconds)
{
    UCharacterMovementComponent* Movement = GetCharacterMovement();
    if (!Movement)
    {
        return;
    }

    if (GetController())
    {
        // Mouse axes arrive as per-frame deltas; stick axes are normalized values.
        // A shared sensitivity keeps both usable without accumulating input state.
        AddControllerYawInput(YawInput * 0.65f);
        AddControllerPitchInput(PitchInput * 0.65f);
    }

    FVector Velocity = Movement->Velocity;
    const FVector Forward = GetActorForwardVector();
    const FVector Right = GetActorRightVector();
    const FVector InputDirection = (Forward * ForwardInput + Right * StrafeInput
        + FVector::UpVector * LiftInput).GetClampedToMaxSize(1.0f);

    const bool bBoosting = bBoostHeld && BoostMeter > 0.0f;
    const float AccelerationScale = bBoosting ? 1.85f : 1.0f;
    Velocity += InputDirection * FlightAccelerationCmPerSecondSquared * AccelerationScale * DeltaSeconds;

    if (bBoosting)
    {
        BoostMeter = FMath::Max(0.0f, BoostMeter - BoostDrainPerSecond * DeltaSeconds);
        Velocity += Forward * 3200.0f * DeltaSeconds;
        BoostCameraLagSeconds = 0.20f;
    }
    else
    {
        BoostMeter = FMath::Min(1.0f, BoostMeter + 0.035f * DeltaSeconds);
    }

    if (bBrakeHeld)
    {
        Velocity = FMath::VInterpTo(Velocity, FVector::ZeroVector, DeltaSeconds, 2.8f);
    }
    else
    {
        Velocity *= FMath::Exp(-CruiseDragPerSecond * DeltaSeconds);
    }

    const float Speed = Velocity.Size();
    const float SpeedRatio = FMath::Clamp(Speed / MaximumSpeedCmPerSecond, 0.0f, 1.0f);
    if (Velocity.Z < -800.0f || (Forward.Z < -0.20f && ForwardInput > 0.15f))
    {
        const float AltitudeLossRate = FMath::Max(0.0f, -Velocity.Z - 800.0f);
        DiveEnergy = FMath::Clamp(DiveEnergy + AltitudeLossRate * DeltaSeconds / 9000.0f, 0.0f, 1.0f);
    }

    if (PitchInput > 0.35f && DiveEnergy > 0.25f)
    {
        const FVector PullOutDirection = FVector(Forward.X, Forward.Y, FMath::Max(0.0f, Forward.Z)).GetSafeNormal();
        Velocity += PullOutDirection * (2600.0f + 4300.0f * DiveEnergy);
        DiveEnergy *= 0.18f;
        SlingshotStateSeconds = 0.28f;
        BoostCameraLagSeconds = 0.22f;
        if (UInvincibleTelemetrySubsystem* Telemetry = GetWorld()->GetSubsystem<UInvincibleTelemetrySubsystem>())
        {
            Telemetry->RecordEvent(TEXT("flight_slingshot"), this, nullptr);
        }
    }

    const FVector HorizontalVelocity(Velocity.X, Velocity.Y, 0.0f);
    const float HorizontalSpeed = HorizontalVelocity.Size();
    if (HorizontalSpeed > 300.0f)
    {
        const FVector DesiredDirection = FVector(Forward.X, Forward.Y, 0.0f).GetSafeNormal();
        const float Grip = FMath::Lerp(3.2f, 0.42f, SpeedRatio);
        const FVector Reoriented = FMath::VInterpTo(
            HorizontalVelocity, DesiredDirection * HorizontalSpeed, DeltaSeconds, Grip);
        Velocity.X = Reoriented.X;
        Velocity.Y = Reoriented.Y;
    }

    const float MaximumAllowedSpeed = bBoosting ? MaximumSpeedCmPerSecond * 1.12f : MaximumSpeedCmPerSecond;
    Velocity = Velocity.GetClampedToMaxSize(MaximumAllowedSpeed);
    Movement->Velocity = Velocity;

    if (SlingshotStateSeconds > 0.0f)
    {
        SlingshotStateSeconds = FMath::Max(0.0f, SlingshotStateSeconds - DeltaSeconds);
    }
}

void AInvincibleHeroCharacter::UpdateFlightPresentation(float DeltaSeconds)
{
    const float Speed = GetVelocity().Size();
    const float SpeedRatio = FMath::Clamp(Speed / MaximumSpeedCmPerSecond, 0.0f, 1.0f);
    const float CurrentYaw = GetActorRotation().Yaw;
    const float YawRate = FMath::FindDeltaAngleDegrees(LastActorYaw, CurrentYaw) / DeltaSeconds;
    LastActorYaw = CurrentYaw;

    const float TargetBank = FMath::Clamp(-YawRate * SpeedRatio * 0.075f, -45.0f, 45.0f);
    CurrentBankDegrees = FMath::FInterpTo(CurrentBankDegrees, TargetBank, DeltaSeconds, 5.0f);
    if (GetMesh())
    {
        GetMesh()->SetRelativeRotation(BaseMeshRelativeRotation + FRotator(0.0f, 0.0f, CurrentBankDegrees));
    }

    if (FollowCamera)
    {
        const float TargetFov = FMath::Lerp(70.0f, 96.0f, SpeedRatio);
        FollowCamera->SetFieldOfView(FMath::FInterpTo(FollowCamera->FieldOfView, TargetFov, DeltaSeconds, 3.5f));
    }

    if (CameraBoom && BoostCameraLagSeconds > 0.0f)
    {
        BoostCameraLagSeconds = FMath::Max(0.0f, BoostCameraLagSeconds - DeltaSeconds);
        CameraBoom->TargetArmLength = FMath::FInterpTo(CameraBoom->TargetArmLength, 610.0f, DeltaSeconds, 5.0f);
    }
    else if (CameraBoom)
    {
        CameraBoom->TargetArmLength = FMath::FInterpTo(CameraBoom->TargetArmLength, 520.0f, DeltaSeconds, 2.0f);
    }

    const bool bNearMiss = Speed > 1800.0f && CheckNearMiss();
    EInvincibleFlightState DesiredState = EInvincibleFlightState::Hover;
    if (bNearMiss)
    {
        DesiredState = EInvincibleFlightState::WallSkim;
        BoostMeter = FMath::Min(1.0f, BoostMeter + 0.10f * DeltaSeconds);
    }
    else if (bBoostHeld && BoostMeter > 0.0f)
    {
        DesiredState = EInvincibleFlightState::Boost;
    }
    else if (SlingshotStateSeconds > 0.0f)
    {
        DesiredState = EInvincibleFlightState::Slingshot;
    }
    else if (GetVelocity().Z < -800.0f)
    {
        DesiredState = EInvincibleFlightState::Dive;
    }
    else if (Speed > 450.0f || ForwardInput > 0.1f)
    {
        DesiredState = EInvincibleFlightState::Cruise;
    }
    SetFlightState(DesiredState);
}

bool AInvincibleHeroCharacter::CheckNearMiss()
{
    UWorld* World = GetWorld();
    if (!World)
    {
        return false;
    }

    const FVector Start = GetActorLocation();
    const FVector Right = GetActorRightVector();
    const FVector Forward = GetActorForwardVector();
    FCollisionQueryParams QueryParams(SCENE_QUERY_STAT(InvincibleFlightNearMiss), false, this);
    const FCollisionShape Probe = FCollisionShape::MakeSphere(95.0f);
    FHitResult Hit;
    const bool bHitRight = World->SweepSingleByChannel(
        Hit, Start, Start + Right * 360.0f, FQuat::Identity, ECC_Visibility, Probe, QueryParams);
    if (bHitRight)
    {
        return true;
    }

    const bool bHitLeft = World->SweepSingleByChannel(
        Hit, Start, Start - Right * 360.0f, FQuat::Identity, ECC_Visibility, Probe, QueryParams);
    if (bHitLeft)
    {
        return true;
    }

    return World->SweepSingleByChannel(
        Hit, Start, Start - FVector::UpVector * 300.0f + Forward * 80.0f,
        FQuat::Identity, ECC_Visibility, Probe, QueryParams);
}

void AInvincibleHeroCharacter::SetFlightState(EInvincibleFlightState NewState)
{
    if (FlightState == NewState)
    {
        return;
    }

    const EInvincibleFlightState Previous = FlightState;
    FlightState = NewState;
    OnFlightStateChanged(Previous, NewState);

    if (UInvincibleTelemetrySubsystem* Telemetry = GetWorld()->GetSubsystem<UInvincibleTelemetrySubsystem>())
    {
        const UEnum* Enum = StaticEnum<EInvincibleFlightState>();
        const FString StateName = Enum ? Enum->GetNameStringByValue(static_cast<int64>(NewState)) : TEXT("Unknown");
        Telemetry->RecordEvent(FName(*FString::Printf(TEXT("flight_state_%s"), *StateName)), this, nullptr);
    }
}

float AInvincibleHeroCharacter::GetSpeedMetersPerSecond() const
{
    return GetVelocity().Size() * 0.01f;
}

void AInvincibleHeroCharacter::OnForward(const FInputActionValue& Value) { ForwardInput = Value.Get<float>(); }
void AInvincibleHeroCharacter::OnStrafe(const FInputActionValue& Value) { StrafeInput = Value.Get<float>(); }
void AInvincibleHeroCharacter::OnLift(const FInputActionValue& Value) { LiftInput = Value.Get<float>(); }
void AInvincibleHeroCharacter::OnPitch(const FInputActionValue& Value) { PitchInput = Value.Get<float>(); }
void AInvincibleHeroCharacter::OnYaw(const FInputActionValue& Value) { YawInput = Value.Get<float>(); }

void AInvincibleHeroCharacter::OnBoostStarted(const FInputActionValue& Value) { bBoostHeld = true; }
void AInvincibleHeroCharacter::OnBoostEnded(const FInputActionValue& Value) { bBoostHeld = false; }
void AInvincibleHeroCharacter::OnBrakeStarted(const FInputActionValue& Value) { bBrakeHeld = true; }
void AInvincibleHeroCharacter::OnBrakeEnded(const FInputActionValue& Value) { bBrakeHeld = false; }

void AInvincibleHeroCharacter::OnLightAttackStarted(const FInputActionValue& Value)
{
    ExecuteMeleeAttack(false);
}

void AInvincibleHeroCharacter::OnHeavyAttackStarted(const FInputActionValue& Value)
{
    ExecuteMeleeAttack(true);
}

void AInvincibleHeroCharacter::ExecuteMeleeAttack(bool bHeavyAttack)
{
    UWorld* World = GetWorld();
    if (!World)
    {
        return;
    }

    const double Now = World->GetTimeSeconds();
    float& NextAllowedTime = bHeavyAttack ? NextHeavyAttackSeconds : NextLightAttackSeconds;
    if (Now < NextAllowedTime)
    {
        return;
    }

    float Damage = bHeavyAttack ? 38.0f : 16.0f;
    const float Reach = bHeavyAttack ? 285.0f : 215.0f;
    const float Radius = bHeavyAttack ? 92.0f : 68.0f;
    const float Cooldown = bHeavyAttack ? 0.78f : 0.32f;
    NextAllowedTime = Now + Cooldown;

    if (!bHeavyAttack)
    {
        if (LastLightAttackSeconds < 0.0 || Now - LastLightAttackSeconds > 0.90)
        {
            LightComboStep = 0;
        }
        LightComboStep = static_cast<uint8>((LightComboStep % 3) + 1);
        LastLightAttackSeconds = Now;
        Damage *= LightComboStep == 3 ? 1.55f : (LightComboStep == 2 ? 1.20f : 1.0f);
    }
    else
    {
        LightComboStep = 0;
        LastLightAttackSeconds = -1.0;
    }

    const FVector Start = GetActorLocation() + FVector::UpVector * 35.0f;
    const FVector End = Start + GetActorForwardVector() * Reach;
    FCollisionQueryParams QueryParams(SCENE_QUERY_STAT(InvincibleMeleeAttack), false, this);
    QueryParams.AddIgnoredActor(this);

    TArray<FHitResult> Hits;
    World->SweepMultiByChannel(
        Hits, Start, End, FQuat::Identity, ECC_Pawn,
        FCollisionShape::MakeSphere(Radius), QueryParams);

    bool bAppliedDamage = false;
    TSet<AActor*> DamagedActors;
    for (const FHitResult& Hit : Hits)
    {
        AActor* Target = Hit.GetActor();
        if (!IsValid(Target) || DamagedActors.Contains(Target))
        {
            continue;
        }
        DamagedActors.Add(Target);

        UGameplayStatics::ApplyDamage(
            Target, Damage, GetController(), this, UDamageType::StaticClass());

        const FVector KnockbackDirection =
            (Target->GetActorLocation() - GetActorLocation()).GetSafeNormal();
        if (ACharacter* TargetCharacter = Cast<ACharacter>(Target))
        {
            const float HorizontalForce = bHeavyAttack ? 1050.0f : 420.0f;
            const float VerticalForce = bHeavyAttack ? 360.0f : 110.0f;
            TargetCharacter->LaunchCharacter(
                KnockbackDirection * HorizontalForce + FVector::UpVector * VerticalForce,
                true, true);
        }
        else if (UPrimitiveComponent* RootPrimitive = Cast<UPrimitiveComponent>(Target->GetRootComponent()))
        {
            if (RootPrimitive->IsSimulatingPhysics())
            {
                RootPrimitive->AddImpulse(
                    KnockbackDirection * (bHeavyAttack ? 85000.0f : 30000.0f), NAME_None, true);
            }
        }

        bAppliedDamage = true;
        if (UInvincibleTelemetrySubsystem* Telemetry = World->GetSubsystem<UInvincibleTelemetrySubsystem>())
        {
            Telemetry->RecordEvent(
                bHeavyAttack ? FName(TEXT("combat_heavy_hit")) : FName(TEXT("combat_light_hit")),
                this, Target);
        }
    }

    if (bAppliedDamage)
    {
        // Generic force feedback provides a controller rumble fallback on Android gamepads.
        // Stronger, longer feedback makes heavy hits feel distinct from light combo hits.
        if (APlayerController* PlayerController = Cast<APlayerController>(GetController()))
        {
            const float RumbleIntensity = bHeavyAttack ? 0.85f : 0.38f;
            const float RumbleDuration = bHeavyAttack ? 0.20f : 0.09f;
            PlayerController->PlayDynamicForceFeedback(
                RumbleIntensity, RumbleDuration,
                true, true, true, true,
                EDynamicForceFeedbackAction::Start, 0);
        }
    }

    if (UInvincibleTelemetrySubsystem* Telemetry = World->GetSubsystem<UInvincibleTelemetrySubsystem>())
    {
        const FName EventName = bHeavyAttack
            ? (bAppliedDamage ? FName(TEXT("combat_heavy_attack_hit")) : FName(TEXT("combat_heavy_attack_miss")))
            : (bAppliedDamage ? FName(TEXT("combat_light_attack_hit")) : FName(TEXT("combat_light_attack_miss")));
        Telemetry->RecordEvent(EventName, this, nullptr);
    }
}
