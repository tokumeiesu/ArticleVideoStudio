#include "../Core/native_llama/AvsLlamaUtf8800.h"
#include <cassert>
#include <string>
int main(){
    std::string out;
    AvsLlamaUtf8800 g;
    assert(g.push("A\xe3",2,out)&&out=="A");
    assert(g.push("\x81",1,out)&&out.empty());
    assert(g.push("\x82!",2,out)&&out=="\xe3\x81\x82!");
    assert(g.push("\xf0\x9f",2,out)&&out.empty());
    assert(g.push("\x9a\x80",2,out)&&out=="\xf0\x9f\x9a\x80");
    assert(g.push("B\xe3\x81",3,out)&&out=="B");
    // Token limit with pending bytes leaves any already completed text intact.
    AvsLlamaUtf8800 bounded;
    assert(bounded.push("\xe3",1,out)&&out.empty());
    for(auto invalid : {std::string("\xc0\xaf"),std::string("\xed\xa0\x80"),
        std::string("\xf4\x90\x80\x80"),std::string("\x80"),std::string("\xe3\x81" "A")}) {
        AvsLlamaUtf8800 x;
        assert(!x.push(invalid.data(),invalid.size(),out));
    }
    for(const auto& scalar:{std::string("\xc2\x80"),std::string("\xe0\xa0\x80"),std::string("\xf4\x8f\xbf\xbf")}){
        for(std::size_t i=1;i<scalar.size();++i){
            AvsLlamaUtf8800 x;
            assert(x.push(scalar.data(),i,out)&&out.empty());
            assert(x.push(scalar.data()+i,scalar.size()-i,out)&&out==scalar);
        }
    }
}

