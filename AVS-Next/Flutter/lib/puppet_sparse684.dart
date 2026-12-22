/// Scalar sparse key resolution based on the supplied nicxlive
/// core/param/binding_impl.hpp reInterpolate (commit 4f692e8).
/// Authored flags and input values are never modified. This mirrors the
/// upstream staged passes, including the intersection/commit ordering.
class PuppetSparse684 {
  static List<List<double>> resolve(List<double> xs,List<double> ys,List<List<double?>> authored){
    final nx=xs.length,ny=ys.length;
    if(nx==0||ny==0||nx*ny>256||authored.length!=nx||authored.any((r)=>r.length!=ny))throw const FormatException('Sparse key dimensions');
    for(final axis in [xs,ys]){
      for(var i=0;i<axis.length;i++){
        if(!axis[i].isFinite||(i>0&&axis[i]<=axis[i-1]))throw const FormatException('Sparse key axis');
      }
    }
    if(authored.any((r)=>r.any((v)=>v!=null&&(!v.isFinite||v.abs()>1e9))))throw const FormatException('Sparse key value');
    final values=[for(final row in authored)[for(final v in row)v??0.0]];
    final valid=[for(final row in authored)[for(final v in row)v!=null]];
    var count=valid.fold<int>(0,(n,r)=>n+r.where((v)=>v).length);
    if(count==0)throw const FormatException('No authored sparse keys');
    final fresh=List.generate(nx,(_)=>List.filled(ny,false));
    final distance=List.generate(nx,(_)=>List.filled(ny,0.0));
    final commits=<(int,int)>[];
    double mix(double a,double b,double t)=>a*(1.0-t)+b*t;
    double get(bool swap,int a,int b)=>swap?values[b][a]:values[a][b];
    bool has(bool swap,int a,int b)=>swap?valid[b][a]:valid[a][b];
    bool isNew(bool swap,int a,int b)=>swap?fresh[b][a]:fresh[a][b];
    double dist(bool swap,int a,int b)=>swap?distance[b][a]:distance[a][b];
    void put(bool swap,int a,int b,double v,double d){
      final x=swap?b:a,y=swap?a:b;
      if(valid[x][y])return;
      if(!v.isFinite||v.abs()>1e9)throw const FormatException('Sparse key overflow');
      values[x][y]=v;distance[x][y]=d;fresh[x][y]=true;commits.add((x,y));
    }
    void interpolate(bool swap){
      final major=swap?ny:nx,minor=swap?nx:ny,axis=swap?xs:ys;
      var intersection=false;
      for(var i=0;i<major;i++){
        var l=0;
        while(l<minor&&!has(swap,i,l)){l++;}
        if(l>=minor)continue;
        while(true){
          while(l<minor-1&&has(swap,i,l+1)){l++;}
          if(l>=minor-1)break;
          var r=l+1;
          while(r<minor&&!has(swap,i,r)){r++;}
          if(r>=minor)break;
          for(var m=l+1;m<r;m++){
            final v=mix(get(swap,i,l),get(swap,i,r),(axis[m]-axis[l])/(axis[r]-axis[l]));
            if(swap&&isNew(swap,i,m)){
              if(!intersection)commits.clear();
              put(swap,i,m,mix(v,get(swap,i,m),0.5),0.0);intersection=true;
            }
            if(!intersection)put(swap,i,m,v,0.0);
          }
          l=r;
        }
      }
    }
    void corner(int x,int y,int dx,int dy){
      final base=values[x][y];
      put(false,x+dx,y+dy,base+(values[x+dx][y]-base)+(values[x][y+dy]-base),0.0);
    }
    void corners(){
      for(var x=0;x<nx-1;x++){for(var y=0;y<ny-1;y++){
        final a=valid[x][y],b=valid[x+1][y],c=valid[x][y+1],d=valid[x+1][y+1];
        if(a&&b&&c&&!d){corner(x,y,1,1);}
        else if(a&&b&&!c&&d){corner(x+1,y,-1,1);}
        else if(a&&!b&&c&&d){corner(x,y+1,1,-1);}
        else if(!a&&b&&c&&d){corner(x+1,y+1,-1,-1);}
      }}
    }
    void extend(bool swap){
      final major=swap?ny:nx,minor=swap?nx:ny,axis=swap?xs:ys;
      var intersection=false;
      for(var i=0;i<major;i++){
        var j=0;while(j<minor&&!has(swap,i,j)){j++;}
        if(j>=minor)continue;
        void edge(int k,int anchor){
          final d=(axis[k]-axis[anchor]).abs(),v=get(swap,i,anchor);
          if(swap&&isNew(swap,i,k)){
            if(!intersection)commits.clear();
            final old=dist(swap,i,k),f=d/(d+old*old/d);
            put(swap,i,k,mix(v,get(swap,i,k),f),d);intersection=true;
          }
          if(!intersection)put(swap,i,k,v,d);
        }
        for(var k=0;k<j;k++){edge(k,j);}
        j=minor-1;while(j>=0&&!has(swap,i,j)){j--;}
        for(var k=j+1;k<minor;k++){edge(k,j);}
      }
    }
    while(count<nx*ny){
      for(final r in fresh){r.fillRange(0,ny,false);}
      interpolate(false);interpolate(true);
      if(commits.isEmpty)corners();
      if(commits.isEmpty){extend(false);extend(true);}
      if(commits.isEmpty)throw const FormatException('Unresolved sparse keys');
      for(final (x,y) in commits){if(!valid[x][y]){valid[x][y]=true;count++;}}
      commits.clear();
    }
    return values;
  }
}
