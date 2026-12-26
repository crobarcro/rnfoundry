classdef RadialSlottedSimulation
    %RADIALSLOTTEDSIMULATION Electrical and shaft dynamics of a prepared PM machine.
    % State is phase currents (A), then, for applied-torque runs only,
    % mechanical angle (rad) and angular velocity (rad/s). For an active
    % rectifier the last two states are the d and q current error integrals.
    properties (SetAccess=private)
        Prepared
        Scenario
        InitialState
        PhasePositions
    end
    methods
        function obj=RadialSlottedSimulation(prepared,scenario)
            o=rnfoundry.em.rotary.radial.resolveSimulationScenario(prepared,scenario);
            obj.Prepared=prepared;
            obj.Scenario=o;
            obj.InitialState=o.InitialCurrent;
            if o.Coupled
                obj.InitialState=[obj.InitialState;o.InitialAngle;o.InitialSpeed];
            end
            obj.InitialState=[obj.InitialState;o.InitialIntegral];
            positions=coilpos(numel(o.InitialCurrent));
            obj.PhasePositions=positions(:);
        end

        function [dy,sample]=evaluate(obj,t,y)
            % EVALUATE Return the ODE right hand side and optional named outputs.
            o=obj.Scenario; p=obj.Prepared; m=p.Machine; w=m.Armature.Winding;
            n=numel(obj.PhasePositions);
            if ~isnumeric(t) || ~isscalar(t) || ~isreal(t) || ~isfinite(t) || ...
                    ~isnumeric(y) || ~isvector(y) || numel(y)~=numel(obj.InitialState) || ...
                    ~isreal(y) || any(~isfinite(y(:)))
                error('rnfoundry:em:InvalidSimulationState','Supply a finite time and one complete state vector.');
            end
            y=y(:);
            current=y(1:n);
            if o.Coupled
                theta=y(n+1);
                omega=y(n+2);
            elseif isscalar(o.Speed)
                omega=o.Speed;
                theta=o.InitialAngle+(t-o.Time(1))*omega;
            else
                theta=ppval(o.AnglePP,t);
                omega=ppval(o.SpeedPP,t);
            end
            x=theta/m.PoleSpan;
            pos=obj.PhasePositions-o.FieldDirection*x;
            gradient=p.Magnetic.FluxLinkageModel.derivative(pos)/m.PoleSpan;
            emf=gradient(:)*(o.FieldDirection*omega*w.CoilsPerBranch);
            resistance=phaseResistance(o,w.Conductor.StrandDiameter/2,omega,m.PoleSpan);
            controllerRate=[];
            if o.OpenCircuit
                di=zeros(n,1);
                voltage=emf;
            elseif ~isempty(o.Rectifier)
                [voltage,controllerRate,control]=o.Rectifier.evaluate(t,theta,omega,current,y(end-1:end),p);
                di=o.TotalL\(emf-resistance*current-voltage);
            else
                voltage=o.TerminalVoltage;
                if isa(voltage,'function_handle')
                    voltage=checkedInput(voltage(t,theta,omega,current),n,'TerminalVoltage');
                end
                passive=isempty(voltage);
                if passive, voltage=zeros(n,1); end
                di=o.TotalL\(emf-(resistance+o.LoadResistance)*current-voltage);
                if passive
                    voltage=o.LoadResistance*current+o.LoadInductance*di;
                end
            end
            dy=di;
            if ~o.Coupled && nargout<2
                dy=[dy;controllerRate];
                return
            end
            coil=current/w.ParallelBranches;
            electromagnetic=-o.FieldDirection*(coil.'*gradient(:))*w.CoilsPerPhase*o.Copies;
            core=0; winding=0;
            if o.IncludeLosses
                core=o.NoOfMachines*p.Losses.Core.evaluateRotary(x,omega);
                winding=o.NoOfMachines*p.Losses.WindingExternalFieldEddyCurrentLossModel.evaluate(x,omega);
            end
            torque.Electromagnetic=electromagnetic;
            torque.CoreLoss=power2force(omega,core);
            torque.WindingLoss=power2force(omega,winding);
            torque.Total=electromagnetic+torque.CoreLoss+torque.WindingLoss;
            if o.Coupled
                applied=o.AppliedTorque;
                if isa(applied,'function_handle')
                    applied=checkedInput(applied(t,theta,omega),1,'AppliedTorque');
                end
                torque.Applied=applied;
                torque.Damping=-o.Damping*omega;
                torque.Net=torque.Total+torque.Applied+torque.Damping;
                dy=[di;omega;torque.Net/o.Inertia];
            end
            dy=[dy;controllerRate];
            if nargout<2, return; end
            % torquefcn_RADIAL_SLOTTED reports the raw cogging waveform
            % separately. It contributes neither to Total nor acceleration.
            torque.Cogging=p.Magnetic.CoggingTorqueModel.evaluate(x);
            power.Converted=o.Copies*(emf.'*current);
            power.Copper=o.Copies*resistance*(current.'*current);
            power.Terminal=o.Copies*(voltage.'*current);
            power.CoreLoss=core;
            power.WindingLoss=winding;
            sample=struct('Time',t,'Angle',theta,'Speed',omega, ...
                'PhaseCurrent',current.','CoilCurrent',coil.','CurrentDerivative',di.', ...
                'PhaseResistance',resistance,'FluxGradient',gradient(:).', ...
                'EMF',emf.','TerminalVoltage',voltage.','Torque',torque,'Power',power);
            if o.Coupled, sample.Acceleration=dy(n+2); end
            if ~isempty(o.Rectifier)
                sample.Rectifier=control;
                sample.Power.Conduction=o.Copies*o.Rectifier.Rds*(current.'*current);
                sample.Power.DC=power.Terminal-sample.Power.Conduction;
            end
        end

        function result=run(obj)
            % RUN Integrate, then evaluate observables only at accepted outputs.
            o=obj.Scenario;
            solver=o.Solver;
            rhs=@(t,y)obj.evaluate(t,y);
            if isempty(odeget(o.ODEOptions,'Events',[]))
                [time,state]=solver(rhs,o.Time,obj.InitialState,o.ODEOptions);
                te=[]; ye=[]; ie=[];
            else
                [time,state,te,ye,ie]=solver(rhs,o.Time,obj.InitialState,o.ODEOptions);
            end
            if ~isnumeric(time) || ~isreal(time) || isempty(time) || ~isvector(time) || ...
                    any(~isfinite(time)) || any(diff(time)<=0) || ~isnumeric(state) || ...
                    ~isequal(size(state),[numel(time) numel(obj.InitialState)])
                error('rnfoundry:em:InvalidSolverOutput','Expected increasing output times and a state row per time.');
            end
            for k=numel(time):-1:1
                [~,samples(k)]=obj.evaluate(time(k),state(k,:)); %#ok<AGROW>
            end
            result=collectSamples(samples);
            result.Events=struct('Time',te(:),'State',ye,'Index',ie(:));
            result.FinalState=state(end,:).';
            result.ReachedEnd=time(end)>=o.Time(end);
        end
    end
end

function result=collectSamples(samples)
names=fieldnames(samples);
for j=1:numel(names)
    key=names{j};
    if isstruct(samples(1).(key))
        result.(key)=collectSamples([samples.(key)]);
    else
        result.(key)=vertcat(samples.(key));
    end
end
end

function value=checkedInput(value,n,name)
if ~isnumeric(value) || ~isreal(value) || ~isvector(value) || numel(value)~=n || any(~isfinite(value(:)))
    error('rnfoundry:em:InvalidSimulationInput','%s must return %d finite real values.',name,n);
end
value=double(value(:));
end

function r=phaseResistance(o,radius,omega,poleSpan)
r=o.PhaseR;
if ~o.SkinEffect || omega==0, return; end
delta=skindepth(o.Resistivity,1,abs(omega)/(2*poleSpan));
if radius>7*delta
    r=r*(radius/(2*delta)+.25+3*delta/(32*radius));
else
    r=r*(1+radius^2/(4*delta^2));
end
end
