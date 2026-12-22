"""Bounded note expression settings shared by the two existing vocal jobs."""
import math

def validate(rows, score):
    if type(rows) is not list or len(rows)>128:raise ValueError('expression row limit')
    ids={n['id'] for n in score['notes']};out={}
    bounds={'startCents':(-200,200),'endCents':(-200,200),'depthCents':(0,100),'periodMs':(80,500),'lengthPercent':(0,100)}
    for row in rows:
        if type(row) is not dict or set(row) not in (set(bounds)|{'noteId'},set(bounds)|{'noteId','curve'}):raise ValueError('invalid expression fields')
        i=row['noteId']
        if type(i) is not int or i not in ids or i in out:raise ValueError('invalid/duplicate expression note ID')
        for k,(lo,hi) in bounds.items():
            if type(row[k]) is not int or not lo<=row[k]<=hi:raise ValueError('invalid '+k)
        if 'curve' in row:
            points=row['curve']
            if type(points) is not list or not 2<=len(points)<=64:raise ValueError('curve point count')
            last=-1
            for point in points:
                if type(point) is not dict or set(point)!={'at','cents'} or type(point['at']) is not int or type(point['cents']) is not int or not last<point['at']<=1000 or not -200<=point['cents']<=200:raise ValueError('invalid curve point')
                last=point['at']
            if points[0]!={'at':0,'cents':row['startCents']} or points[-1]!={'at':1000,'cents':row['endCents']}:raise ValueError('curve endpoint mismatch')
        out[i]=row.copy()
    return out

def active(row):
    return bool(row and (any(p['cents'] for p in points(row)) or row['depthCents'] and row['lengthPercent']))

def points(row):
    return row.get('curve',[dict(at=0,cents=row['startCents']),dict(at=1000,cents=row['endCents'])])

def cents(row,t,duration):
    """t and duration in seconds. Linear bend, tail vibrato with 20% fades."""
    if not row:return 0.
    u=min(1000.,max(0.,1000*t/duration));p=points(row)
    for a,b in zip(p,p[1:]):
        if u<=b['at']:
            value=a['cents']+(b['cents']-a['cents'])*(u-a['at'])/(b['at']-a['at']);break
    length=duration*row['lengthPercent']/100.;elapsed=t-(duration-length)
    if length>0 and 0<elapsed<length:
        value+=row['depthCents']*min(1.,elapsed/(.2*length),(length-elapsed)/(.2*length))*math.sin(2*math.pi*elapsed/(row['periodMs']/1000.))
    return value
