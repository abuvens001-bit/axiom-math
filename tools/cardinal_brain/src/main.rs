use serde_json::{json, Value};
use std::{env, fs, path::Path};

const INPUTS: usize = 8;
const HIDDEN: usize = 12;
const ACTIONS: usize = 7;
const TARGET: u64 = 1_000_000_000;
const CHECKPOINT_EVERY: u64 = 1_000_000;

#[derive(Clone)]
struct Net {
    w1: [[f64; INPUTS]; HIDDEN],
    b1: [f64; HIDDEN],
    w2: [[f64; HIDDEN]; ACTIONS],
    b2: [f64; ACTIONS],
    baseline: [f64; ACTIONS],
    counts: [u64; ACTIONS],
}
impl Net {
    fn new() -> Self {
        let mut n = Self { w1:[[0.0;INPUTS];HIDDEN], b1:[0.0;HIDDEN], w2:[[0.0;HIDDEN];ACTIONS], b2:[0.0;ACTIONS], baseline:[0.0;ACTIONS], counts:[0;ACTIONS] };
        for h in 0..HIDDEN { for i in 0..INPUTS { n.w1[h][i] = (((h*17+i*13+3)%29) as f64-14.0)*0.003; } }
        for a in 0..ACTIONS { for h in 0..HIDDEN { n.w2[a][h] = (((a*19+h*7+5)%31) as f64-15.0)*0.003; } }
        n
    }
    fn load(path:&str)->Self {
        let Ok(s)=fs::read_to_string(path) else{return Self::new()};
        let Ok(v)=serde_json::from_str::<Value>(&s) else{return Self::new()};
        let mut n=Self::new();
        for h in 0..HIDDEN { for i in 0..INPUTS { n.w1[h][i]=v["w1"][h][i].as_f64().unwrap_or(n.w1[h][i]); } n.b1[h]=v["b1"][h].as_f64().unwrap_or(0.0); }
        for a in 0..ACTIONS { for h in 0..HIDDEN { n.w2[a][h]=v["w2"][a][h].as_f64().unwrap_or(n.w2[a][h]); } n.b2[a]=v["b2"][a].as_f64().unwrap_or(0.0); n.baseline[a]=v["baseline"][a].as_f64().unwrap_or(0.0); n.counts[a]=v["counts"][a].as_u64().unwrap_or(0); }
        n
    }
    fn forward(&self,x:&[f64;INPUTS])->([f64;HIDDEN],[f64;ACTIONS]) {
        let mut h=[0.0;HIDDEN];
        for j in 0..HIDDEN { let mut z=self.b1[j]; for i in 0..INPUTS {z+=self.w1[j][i]*x[i];} h[j]=z.tanh(); }
        let mut logits=[0.0;ACTIONS];
        for a in 0..ACTIONS { let mut z=self.b2[a]; for j in 0..HIDDEN {z+=self.w2[a][j]*h[j];} logits[a]=z; }
        (h,logits)
    }
    fn save(&self,path:&str,episodes:u64) {
        let v=json!({"version":1,"architecture":[INPUTS,HIDDEN,ACTIONS],"trained_episodes":episodes,"w1":self.w1,"b1":self.b1,"w2":self.w2,"b2":self.b2,"baseline":self.baseline,"counts":self.counts});
        if let Some(p)=Path::new(path).parent(){let _=fs::create_dir_all(p);}
        let tmp=format!("{path}.tmp"); fs::write(&tmp,serde_json::to_vec(&v).unwrap()).expect("write checkpoint"); fs::rename(tmp,path).expect("replace checkpoint");
    }
}
fn scenario(ep:u64)->[f64;INPUTS] {
    let mut s=ep.wrapping_add(0x9E3779B97F4A7C15);
    let mut r=[0.0;INPUTS];
    for x in &mut r { s^=s>>12; s^=s<<25; s^=s>>27; *x=((s.wrapping_mul(0x2545F4914F6CDD1D)>>11) as f64)/( (1u64<<53) as f64); }
    r
}
// Seven actions: relief, refugees, ruins, neighbours, drought, bandits, darkness.
fn reward(x:&[f64;INPUTS],a:usize)->f64 {
    let food=x[0]; let army=x[1]; let tier=x[2]; let attack=x[3]; let sites=x[4]; let boss_ready=x[5]; let recent_repeat=x[6]; let danger=x[7];
    let mut r=[0.0;ACTIONS];
    r[0]=if food<0.32 {1.0} else {-0.35};
    r[1]=if food>0.48 && sites<0.7 {0.65} else {-0.5};
    r[2]=if sites<0.8 {0.55} else {-0.2};
    r[3]=if tier>0.35 && sites<0.65 {0.5} else {-0.3};
    r[4]=if food>0.55 {0.25} else {-0.8};
    r[5]=if army>0.45 && attack<0.5 && danger>0.25 {0.65} else {-0.65};
    r[6]=if boss_ready>0.65 && army>0.7 && danger>0.35 {0.9} else {-1.0};
    r[a] - recent_repeat*0.5
}
fn main() {
    let args:Vec<String>=env::args().collect();
    let episodes=args.windows(2).find(|w|w[0]=="--episodes").and_then(|w|w[1].parse().ok()).unwrap_or(1_000_000u64);
    let start=args.windows(2).find(|w|w[0]=="--start").and_then(|w|w[1].parse().ok()).unwrap_or(0u64);
    let target=args.windows(2).find(|w|w[0]=="--target").and_then(|w|w[1].parse().ok()).unwrap_or(TARGET);
    let out=args.windows(2).find(|w|w[0]=="--output").map(|w|w[1].as_str()).unwrap_or("assets/cardinal/cardinal_brain.json");
    let mut net=Net::load(out); let mut total=start; let end=start.saturating_add(episodes).min(target);
    let mut rng=0xD1B54A32D192ED03u64 ^ start;
    let mut reward_sum=0.0;
    for ep in start..end {
        let x=scenario(ep);
        let (hidden,logits)=net.forward(&x);
        let max=logits.iter().copied().fold(f64::NEG_INFINITY,f64::max);
        let probs:Vec<f64>=logits.iter().map(|v|(v-max).exp()).collect();
        let sum:f64=probs.iter().sum();
        let mut roll_state=||{rng^=rng>>12;rng^=rng<<25;rng^=rng>>27;(rng.wrapping_mul(0x2545F4914F6CDD1D)>>11) as f64/((1u64<<53) as f64)};
        let roll=roll_state()*sum;
        let mut acc=0.0; let mut action=ACTIONS-1;
        for a in 0..ACTIONS {acc+=probs[a]; if roll<acc {action=a;break;}}
        let p:Vec<f64>=probs.iter().map(|v|v/sum).collect();
        let r=reward(&x,action);
        let advantage=(r-net.baseline[action]).clamp(-2.0,2.0);
        net.counts[action]+=1;
        net.baseline[action]+=0.01*(r-net.baseline[action]);
        let lr=0.015;
        let mut dh=[0.0;HIDDEN];
        for a in 0..ACTIONS {
            let grad=(if a==action {1.0} else {0.0})-p[a];
            for h in 0..HIDDEN { dh[h]+=grad*net.w2[a][h]; net.w2[a][h]+=lr*advantage*grad*hidden[h]; }
            net.b2[a]+=lr*advantage*grad;
        }
        for h in 0..HIDDEN {
            let dz=dh[h]*(1.0-hidden[h]*hidden[h]);
            for i in 0..INPUTS {net.w1[h][i]+=lr*advantage*dz*x[i];}
            net.b1[h]+=lr*advantage*dz;
        }
        reward_sum+=r; total=ep+1;
        if total%CHECKPOINT_EVERY==0 || total==end {net.save(out,total); println!("episodes={total}/{target} mean_reward={:.5}",reward_sum/((total-start) as f64));}
    }
    net.save(out,total);
    println!("TRAINING_CHECKPOINT episodes={total} target={target} complete={}",total>=target);
}
